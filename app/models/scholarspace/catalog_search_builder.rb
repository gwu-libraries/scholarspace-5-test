# frozen_string_literal: true

class Scholarspace::CatalogSearchBuilder < ::CatalogSearchBuilder
  SCHOLARSPACE_MODELS = ["ETD", "AcademicDocument", "JournalIssue"]

  self.default_processor_chain += [:show_only_scholarspace_works]

  def show_only_scholarspace_works(solr_parameters)
    solr_parameters[:fq] ||= []
    solr_parameters[:fq] << "{!terms f=has_model_ssim}#{SCHOLARSPACE_MODELS.join(',')}"
  end
end
