# frozen_string_literal: true

# Generated via
#  `rails generate hyrax:work_resource AcademicDocument`
module Hyrax
  # Generated controller for AcademicDocument
  class AcademicDocumentsController < ApplicationController
    # Adds Hyrax behaviors to the controller.
    include ::WorksControllerBehavior
    self.curation_concern_type = ::AcademicDocument
    self.repository_site = :scholarspace
    copy_blacklight_config_from(::Scholarspace::CatalogController)

    def decide_layout
      action_name == 'show' ? 'scholarspace' : super
    end
  end
end
