# frozen_string_literal: true

# Generated via
#  `rails generate hyrax:work_resource ArchivalDocument`
module Hyrax
  # Generated controller for ArchivalDocument
  class ArchivalDocumentsController < ApplicationController
    # Adds Hyrax behaviors to the controller.
    include ::WorksControllerBehavior
    self.curation_concern_type = ::ArchivalDocument
    self.repository_site = :digitalstacks
    copy_blacklight_config_from(::Digitalstacks::CatalogController)

    def decide_layout
      action_name == 'show' ? 'digitalstacks' : super
    end
  end
end
