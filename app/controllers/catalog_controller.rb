# frozen_string_literal: true

class CatalogController < ApplicationController
  include BlacklightRangeLimit::ControllerOverride
  include Hydra::Catalog
  include Hyrax::FlexibleCatalogBehavior if Hyrax.config.flexible?
  include BlacklightIiifSearch::Controller
  include CatalogRangeValidation

  self.repository_site = nil
  self.search_state_class = Hyrax::SearchState

  before_action :enforce_show_permissions, only: :show

  def self.local_prefixes
    super + ['catalog']
  end

  def self.uploaded_field
    'system_create_dtsi'
  end

  def self.modified_field
    'system_modified_dtsi'
  end

  configure_blacklight do |config|
    config.iiif_search = {
      full_text_field: 'all_text_tsimv',
      object_relation_field: 'parent_work_id_ssim',
      supported_params: %w[q page hocr_markup]
    }

    config.view.gallery.document_component = Blacklight::Gallery::DocumentComponent
    config.view.masonry.document_component = Blacklight::Gallery::DocumentComponent
    config.view.slideshow.document_component = Blacklight::Gallery::SlideshowComponent
    config.show.tile_source_field = :content_metadata_image_iiif_info_ssm
    config.show.partials.insert(1, :openseadragon)
    config.search_builder_class = CatalogSearchBuilder
    config.http_method = Hyrax.config.solr_default_method
    config.default_solr_params = {
      qt: 'search',
      rows: 10,
      qf: 'title_tesim description_tesim creator_tesim keyword_tesim all_text_tsimv'
    }

    config.index.title_field = 'title_tesim'
    config.index.display_type_field = 'has_model_ssim'
    config.index.thumbnail_field = 'thumbnail_path_ss'

    config.add_results_document_tool :bookmark, partial: 'bookmark_control', if: :render_bookmarks_control?
    config.add_results_collection_tool :sort_widget
    config.add_results_collection_tool :per_page_widget
    config.add_results_collection_tool :view_type_group
    config.add_show_tools_partial :bookmark, partial: 'bookmark_control', if: :render_bookmarks_control?
    config.add_show_tools_partial :email, callback: :email_action, validator: :validate_email_params
    config.add_show_tools_partial :sms, if: :render_sms_action?, callback: :sms_action, validator: :validate_sms_params
    config.add_show_tools_partial :citation
    config.add_nav_action :bookmark, partial: 'blacklight/nav/bookmark', if: :render_bookmarks_control?
    config.add_nav_action :search_history, partial: 'blacklight/nav/search_history'

    config.add_facet_field 'human_readable_type_sim', label: 'Type', limit: 5
    config.add_facet_field 'resource_type_sim', label: 'Resource Type', limit: 5
    config.add_facet_field 'creator_sim', label: 'Creator', limit: 5
    config.add_facet_field 'contributor_sim', label: 'Contributor', limit: 5
    config.add_facet_field 'keyword_sim', limit: 5
    config.add_facet_field 'subject_sim', limit: 5
    config.add_facet_field 'language_sim', limit: 5
    config.add_facet_field 'based_near_label_sim', limit: 5
    config.add_facet_field 'publisher_sim', limit: 5
    config.add_facet_field 'member_of_collection_ids_ssim',
                           limit: 5,
                           label: 'Collections',
                           helper_method: :collection_title_by_id
    config.add_facet_field 'year_created_isim', label: 'Date Created',
                           range: { num_segments: 20, max_value: 2500 }
    config.add_facet_field 'generic_type_sim', if: false
    config.add_facet_field 'depositor_ssim', label: 'Depositor', if: false
    config.add_facet_fields_to_solr_request!

    config.add_index_field 'title_tesim', label: 'Title', itemprop: 'name', if: false
    config.add_index_field 'description_tesim', label: 'Description', itemprop: 'description',
                           helper_method: :render_catalog_description
    config.add_index_field 'abstract_tesim', label: 'Abstract', itemprop: 'description',
                           helper_method: :render_catalog_description
    config.add_index_field 'keyword_tesim', label: 'Keyword', itemprop: 'keywords', link_to_facet: 'keyword_sim'
    config.add_index_field 'subject_tesim', label: 'Subject', itemprop: 'about', link_to_facet: 'subject_sim'
    config.add_index_field 'creator_tesim', label: 'Creator', itemprop: 'creator', link_to_facet: 'creator_sim'
    config.add_index_field 'contributor_tesim', label: 'Contributor', itemprop: 'contributor', link_to_facet: 'contributor_sim'
    config.add_index_field 'proxy_depositor_ssim', label: 'Depositor', helper_method: :link_to_profile
    config.add_index_field 'publisher_tesim', label: 'Publisher', itemprop: 'publisher', link_to_facet: 'publisher_sim'
    config.add_index_field 'based_near_label_tesim', label: 'Location', itemprop: 'contentLocation', link_to_facet: 'based_near_label_sim'
    config.add_index_field 'language_tesim', label: 'Language', itemprop: 'inLanguage', link_to_facet: 'language_sim'
    config.add_index_field 'date_uploaded_dtsi', label: 'Date Uploaded', itemprop: 'datePublished', helper_method: :human_readable_date
    config.add_index_field 'date_created_tesim', label: 'Date Created', itemprop: 'dateCreated'
    config.add_index_field 'license_tesim', label: 'License', helper_method: :license_links
    config.add_index_field 'resource_type_tesim', label: 'Resource Type', link_to_facet: 'resource_type_sim'
    config.add_index_field 'identifier_tesim', label: 'Identifier', helper_method: :index_field_link, field_name: 'identifier'
    config.add_index_field Hydra.config.permissions.embargo.release_date,
                           label: 'Embargo release date', helper_method: :human_readable_date
    config.add_index_field Hydra.config.permissions.lease.expiration_date,
                           label: 'Lease expiration date', helper_method: :human_readable_date
    config.add_index_field 'gw_affiliation_tesim', label: 'GW Affiliation'
    config.add_index_field 'doi_tesim', label: 'DOI'
    config.add_index_field 'degree_tesim', label: 'Degree'
    config.add_index_field 'advisor_tesim', label: 'Advisor'
    config.add_index_field 'committee_member_tesim', label: 'Committee Member'
    config.add_index_field 'volume_tesim', label: 'Volume'
    config.add_index_field 'issue_tesim', label: 'Issue'

    config.add_show_field 'title_tesim', label: 'Title'
    config.add_show_field 'description_tesim', label: 'Description'
    config.add_show_field 'keyword_tesim', label: 'Keyword'
    config.add_show_field 'subject_tesim', label: 'Subject'
    config.add_show_field 'creator_tesim', label: 'Creator'
    config.add_show_field 'contributor_tesim', label: 'Contributor'
    config.add_show_field 'publisher_tesim', label: 'Publisher'
    config.add_show_field 'based_near_label_tesim', label: 'Location'
    config.add_show_field 'language_tesim', label: 'Language'
    config.add_show_field 'date_uploaded_dtsi', label: 'Date Uploaded'
    config.add_show_field 'date_modified_dtsi', label: 'Date Modified'
    config.add_show_field 'date_created_tesim', label: 'Date Created'
    config.add_show_field 'rights_statement_tesim', label: 'Rights Statement'
    config.add_show_field 'license_tesim', label: 'License'
    config.add_show_field 'resource_type_tesim', label: 'Resource Type'
    config.add_show_field 'identifier_tesim', label: 'Identifier'
    config.add_show_field 'abstract_tesim', label: 'Abstract'
    config.add_show_field 'gw_affiliation_tesim', label: 'GW Affiliation'
    config.add_show_field 'doi_tesim', label: 'DOI'
    config.add_show_field 'degree_tesim', label: 'Degree'
    config.add_show_field 'advisor_tesim', label: 'Advisor'
    config.add_show_field 'committee_member_tesim', label: 'Committee Member'
    config.add_show_field 'volume_tesim', label: 'Volume'
    config.add_show_field 'issue_tesim', label: 'Issue'

    config.add_search_field 'all_fields', label: 'All Fields',
                            include_in_advanced_search: false, advanced_parse: false do |field|
      # Exclude date point fields (*_dtsi): they are not keyword-searchable and
      # cause Solr's highlighter to fail with "Invalid Date String" errors
      all_names = config.show_fields.values.map(&:field).reject { |f| f.end_with?('_dtsi') }.join(' ')
      field.solr_parameters = { qf: "#{all_names} all_text_tsimv", pf: 'title_tesim' }
    end

    config.add_search_field 'contributor' do |field|
      field.solr_local_parameters = { qf: 'contributor_tesim', pf: 'contributor_tesim' }
    end
    config.add_search_field 'creator' do |field|
      field.solr_local_parameters = { qf: 'creator_tesim', pf: 'creator_tesim' }
    end
    config.add_search_field 'title' do |field|
      field.solr_local_parameters = { qf: 'title_tesim', pf: 'title_tesim' }
    end
    config.add_search_field 'description' do |field|
      field.label = 'Description'
      field.solr_local_parameters = { qf: 'description_tesim', pf: 'description_tesim' }
    end
    config.add_search_field 'publisher' do |field|
      field.solr_local_parameters = { qf: 'publisher_tesim', pf: 'publisher_tesim' }
    end
    config.add_search_field 'date_created' do |field|
      field.solr_local_parameters = { qf: 'created_tesim', pf: 'created_tesim' }
    end
    config.add_search_field 'subject' do |field|
      field.solr_local_parameters = { qf: 'subject_tesim', pf: 'subject_tesim' }
    end
    config.add_search_field 'language' do |field|
      field.solr_local_parameters = { qf: 'language_tesim', pf: 'language_tesim' }
    end
    config.add_search_field 'resource_type' do |field|
      field.solr_local_parameters = { qf: 'resource_type_tesim', pf: 'resource_type_tesim' }
    end
    config.add_search_field 'identifier' do |field|
      field.solr_local_parameters = { qf: 'id_tesim', pf: 'id_tesim' }
    end
    config.add_search_field 'based_near' do |field|
      field.label = 'Location'
      field.solr_local_parameters = { qf: 'based_near_label_tesim', pf: 'based_near_label_tesim' }
    end
    config.add_search_field 'keyword' do |field|
      field.solr_local_parameters = { qf: 'keyword_tesim', pf: 'keyword_tesim' }
    end
    config.add_search_field 'depositor' do |field|
      field.solr_local_parameters = { qf: 'depositor_ssim', pf: 'depositor_ssim' }
    end
    config.add_search_field 'rights_statement' do |field|
      field.solr_local_parameters = { qf: 'rights_statement_tesim', pf: 'rights_statement_tesim' }
    end
    config.add_search_field 'license' do |field|
      field.solr_local_parameters = { qf: 'license_tesim', pf: 'license_tesim' }
    end
    config.add_search_field 'all_text' do |field|
      field.solr_local_parameters = { qf: 'all_text_tsimv', pf: 'all_text_tsimv' }
    end

    config.add_sort_field "score desc, #{uploaded_field} desc", label: 'relevance'
    config.add_sort_field "#{uploaded_field} desc", label: "date uploaded \u25BC"
    config.add_sort_field "#{uploaded_field} asc", label: "date uploaded \u25B2"
    config.add_sort_field "#{modified_field} desc", label: "date modified \u25BC"
    config.add_sort_field "#{modified_field} asc", label: "date modified \u25B2"
    config.spell_max = 5
  end

  def search_action_url(options = {})
    search_catalog_url(options.except(:controller, :action))
  end

  def render_bookmarks_control?
    false
  end
end
