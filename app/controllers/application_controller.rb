class ApplicationController < ActionController::Base
  helper Openseadragon::OpenseadragonHelper
  include Blacklight::Controller
  include Hydra::Controller::ControllerBehavior

  include Hyrax::Controller
  include Hyrax::ThemedLayoutController
  with_themed_layout "1_column"

  class_attribute :repository_site
  helper_method :repository_site

  protect_from_forgery with: :exception
end
