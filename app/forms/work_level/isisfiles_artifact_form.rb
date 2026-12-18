# frozen_string_literal: true

class IsisfilesArtifactForm < Hyrax::Forms::ResourceForm(IsisfilesArtifact)
  if Hyrax.config.work_include_metadata?
    include Hyrax::FormFields(:basic_metadata)
    include Hyrax::FormFields(:isisfiles_artifact)
  end
  check_if_flexible(IsisfilesArtifact)
end
