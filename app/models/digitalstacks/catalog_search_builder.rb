# frozen_string_literal: true

class Digitalstacks::CatalogSearchBuilder < ::CatalogSearchBuilder
  self.default_processor_chain += [:show_only_archival_documents]

  def show_only_archival_documents(solr_parameters)
    solr_parameters[:fq] ||= []
    solr_parameters[:fq] << '{!term f=has_model_ssim}ArchivalDocument'
  end
end
