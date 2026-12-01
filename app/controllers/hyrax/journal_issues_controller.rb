# frozen_string_literal: true

module Hyrax
  class JournalIssuesController < ApplicationController
    # Adds Hyrax behaviors to the controller.
    include ::WorksControllerBehavior
    self.curation_concern_type = ::JournalIssue
    self.repository_site = :scholarspace
    copy_blacklight_config_from(::Scholarspace::CatalogController)

    def decide_layout
      action_name == 'show' ? 'scholarspace' : super
    end
  end
end
