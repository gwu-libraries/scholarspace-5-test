class IsisfilesArtifact < Hyrax::Work
  if Hyrax.config.work_include_metadata?
    include Hyrax::Schema(:core_metadata)
    include Hyrax::Schema(:basic_metadata)
    include Hyrax::Schema(:isisfiles_artifact)
  end
  include HasRepresentativeThumbnail
  include WorkMemberFileSetQueries
end