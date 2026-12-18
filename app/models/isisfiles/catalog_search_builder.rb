# frozen_string_literal: true

class Isisfiles::CatalogSearchBuilder < ::CatalogSearchBuilder
  self.default_processor_chain += [:show_only_isisfiles_artifacts]

  def show_only_isisfiles_artifacts(solr_parameters)
    solr_parameters[:fq] ||= []
    solr_parameters[:fq] << '{!term f=has_model_ssim}IsisfilesArtifact'
  end
end
