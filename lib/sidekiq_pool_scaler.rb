# frozen_string_literal: true

class SidekiqPoolScaler
  POLL_SECONDS = 60
  IDLE_SECONDS = 15 * 60
  IDLE_SAMPLE_TTL = 150
  HEARTBEAT_MAX_AGE = 20

  def initialize(ecs:, cluster:, pools:, key:, logger:)
    @ecs, @cluster, @pools, @key, @logger = ecs, cluster, pools, key, logger
  end

  def tick(redis:, process_list:, now: Time.now.to_f)
    # During a rolling deployment, two default workers may briefly run the controller.
    return unless redis.set("#{@key}:poll", "1", nx: true, ex: POLL_SECONDS - 5)

    response = @ecs.describe_services(cluster: @cluster, services: @pools.values.map { |pool| pool.fetch("service") })
    unless response.failures.empty?
      raise "Cannot describe Sidekiq services: #{response.failures.map(&:reason).join(', ')}"
    end

    services = response.services.to_h { |service| [service.service_arn, service] }
    @pools.each_value { |pool| services.fetch(pool.fetch("service")) }
    processes = process_list.call.group_by(&:tag)
    @pools.each do |name, pool|
      backlog = redis.pipelined { |pipe| pool.fetch("queues").each { |queue| pipe.llen("queue:#{queue}") } }.any?(&:positive?)
      workers = processes.fetch(pool.fetch("tag"), [])
      reconcile(redis, name, services.fetch(pool.fetch("service")), workers, backlog, now)
    end
  end

  private

  def reconcile(redis, name, service, workers, backlog, now)
    idle_key = "#{@key}:#{name}:idle"
    drain_key = "#{@key}:#{name}:drain"

    if service.desired_count.zero?
      redis.del(idle_key, drain_key)
      # Wait for the old, quieted task to exit before starting a replacement.
      if backlog && service.running_count.zero? && service.pending_count.zero?
        set_count(name, service, 1)
      end
      return
    end

    worker = workers.first
    unless service.running_count == 1 && service.pending_count.zero? &&
           service.deployments.size == 1 && service.deployments.first.rollout_state == "COMPLETED" &&
           workers.size == 1 && (now - Float(worker["beat"])).between?(-5, HEARTBEAT_MAX_AGE)
      redis.del(idle_key)
      return
    end

    busy = Integer(worker["busy"])
    if redis.get(drain_key) == worker.identity
      if !worker.stopping?
        worker.quiet!
      elsif busy.zero?
        set_count(name, service, 0)
      end
      return
    end

    if backlog || !busy.zero? || worker.stopping?
      redis.del(idle_key)
      return
    end

    identity, started = redis.get(idle_key)&.split("\n", 2)
    started = identity == worker.identity ? Float(started) : now
    redis.set(idle_key, "#{worker.identity}\n#{started}", ex: IDLE_SAMPLE_TTL)
    return if now - started < IDLE_SECONDS

    # Persist the intent before signaling. A later heartbeat must confirm quiet and no active jobs.
    redis.set(drain_key, worker.identity)
    worker.quiet!
    @logger.info("Quieting Sidekiq #{name} after #{IDLE_SECONDS} idle seconds")
  end

  def set_count(name, service, desired)
    @ecs.update_service(cluster: @cluster, service: service.service_arn, desired_count: desired)
    @logger.info("Set Sidekiq #{name} desired count to #{desired}")
  end
end
