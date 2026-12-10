require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module LibraryRepositories
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2
    config.add_autoload_paths_to_load_path = true

    # I think we have a vestigial fedora adapter somewhere and it's throwing an error in prod - this works for just ensuring we're not using fedora at all.
    config.middleware.delete ActiveFedora::LdpCache

    %w[work_level file_set_level collection_level].each do |level|
      Rails.autoloaders.main.collapse(Rails.root.join('app/indexers', level))
      concerns_path = Rails.root.join('app/indexers', level, 'concerns')
      Rails.autoloaders.main.collapse(concerns_path) if concerns_path.directory?
    end

    %w[work_level file_set_level collection_level].each do |level|
      Rails.autoloaders.main.collapse(Rails.root.join('app/forms', level))
    end

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration can go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded after loading
    # the framework and any gems in your application.
    config.session_store :cookie_store,
                         key:
                           "_#{ENV.fetch('APP_NAME', 'scholarspace')}_session"

    # use SideKiq by default
    # config.active_job.queue_adapter = :inline
    config.active_job.queue_adapter = :sidekiq

    if ENV['RAILS_LOG_TO_STDOUT']
      logger = ActiveSupport::Logger.new($stdout)
      logger.formatter = config.log_formatter
      config.logger = ActiveSupport::TaggedLogging.new(logger)
    end

    # The locale is set by a query parameter, so if it's not found render 404
    config.action_dispatch.rescue_responses.merge!(
      'I18n::InvalidLocale' => :not_found
    )
  end
end
