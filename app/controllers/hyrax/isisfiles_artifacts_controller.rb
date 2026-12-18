# frozen_string_literal: true

module Hyrax
  class IsisfilesArtifactsController < ApplicationController
    include ::WorksControllerBehavior
    self.curation_concern_type = ::IsisfilesArtifact
    self.repository_site = :isisfiles
    copy_blacklight_config_from(::Isisfiles::CatalogController)

    def decide_layout
      action_name == 'show' ? 'isisfiles' : super
    end
  end
end
