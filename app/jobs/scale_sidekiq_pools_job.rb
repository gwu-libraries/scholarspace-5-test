# frozen_string_literal: true

require 'aws-sdk-ecs'
require 'sidekiq/api'
require_relative '../../lib/sidekiq_pool_scaler'

class ScaleSidekiqPoolsJob < ApplicationJob
  queue_as :sidekiq_scaler

  def perform
    scaler = SidekiqPoolScaler.new(
      ecs: Aws::ECS::Client.new(
        region: ENV.fetch('SIDEKIQ_SCALER_REGION'),
        http_open_timeout: 3, http_read_timeout: 3, retry_limit: 0
      ),
      cluster: ENV.fetch('SIDEKIQ_SCALER_CLUSTER'),
      pools: JSON.parse(ENV.fetch('SIDEKIQ_SCALER_POOLS')),
      key: ENV.fetch('SIDEKIQ_SCALER_KEY'),
      logger: Rails.logger
    )

    Sidekiq.redis do |redis|
      scaler.tick(redis: redis, process_list: -> { Sidekiq::ProcessSet.new.to_a })
    end
  end
end
