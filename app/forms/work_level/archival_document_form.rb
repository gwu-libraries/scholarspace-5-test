# frozen_string_literal: true

# Generated via
#  `rails generate hyrax:work_resource ArchivalDocument`
#
# @see https://github.com/samvera/hyrax/wiki/Hyrax-Valkyrie-Usage-Guide#forms
# @see https://github.com/samvera/valkyrie/wiki/ChangeSets-and-Dirty-Tracking
class ArchivalDocumentForm < Hyrax::Forms::ResourceForm(ArchivalDocument)
  if Hyrax.config.work_include_metadata?
    include Hyrax::FormFields(:basic_metadata)
    include Hyrax::FormFields(:archival_document)
  end
  check_if_flexible(ArchivalDocument)

  def primary_terms
    %i[title description creator date_created access_right identifier keyword license]
  end

  def secondary_terms
    []
  end

  # Hyrax places representative, thumbnail, and rendering selectors here.
  def display_additional_fields?
    persisted? && member_ids.present?
  end
end
