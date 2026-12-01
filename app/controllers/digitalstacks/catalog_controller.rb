# frozen_string_literal: true

class Digitalstacks::CatalogController < ::CatalogController
  self.repository_site = :digitalstacks
  layout 'digitalstacks'

  configure_blacklight do |config|
    config.search_builder_class = Digitalstacks::CatalogSearchBuilder
    config.facet_fields.clear
    config.index_fields.clear
    config.show_fields.clear
    config.search_fields.clear

    config.add_facet_field 'creator_sim', label: 'Creator', limit: 5
    config.add_facet_field 'keyword_sim', label: 'Keywords', limit: 5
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
    config.add_index_field 'creator_tesim', label: 'Creator', itemprop: 'creator', link_to_facet: 'creator_sim'
    config.add_index_field 'date_created_tesim', label: 'Date Created', itemprop: 'dateCreated'
    config.add_index_field 'access_right_tesim', label: 'Access Rights'
    config.add_index_field 'identifier_tesim', label: 'Identifier', helper_method: :index_field_link, field_name: 'identifier'
    config.add_index_field 'keyword_tesim', label: 'Keywords', itemprop: 'keywords', link_to_facet: 'keyword_sim'
    config.add_index_field 'license_tesim', label: 'License', helper_method: :license_links

    config.add_show_field 'title_tesim', label: 'Title'
    config.add_show_field 'description_tesim', label: 'Description'
    config.add_show_field 'creator_tesim', label: 'Creator'
    config.add_show_field 'date_created_tesim', label: 'Date Created'
    config.add_show_field 'access_right_tesim', label: 'Access Rights'
    config.add_show_field 'identifier_tesim', label: 'Identifier'
    config.add_show_field 'keyword_tesim', label: 'Keywords'
    config.add_show_field 'license_tesim', label: 'License'

    config.add_search_field 'all_fields', label: 'All Fields',
                            include_in_advanced_search: false, advanced_parse: false do |field|
      all_names = config.show_fields.values.map(&:field).join(' ')
      field.solr_parameters = { qf: "#{all_names} all_text_tsimv", pf: 'title_tesim' }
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
    config.add_search_field 'date_created' do |field|
      field.solr_local_parameters = { qf: 'date_created_tesim', pf: 'date_created_tesim' }
    end
    config.add_search_field 'access_right', label: 'Access Rights' do |field|
      field.solr_local_parameters = { qf: 'access_right_tesim', pf: 'access_right_tesim' }
    end
    config.add_search_field 'identifier' do |field|
      field.solr_local_parameters = { qf: 'identifier_tesim', pf: 'identifier_tesim' }
    end
    config.add_search_field 'keyword', label: 'Keywords' do |field|
      field.solr_local_parameters = { qf: 'keyword_tesim', pf: 'keyword_tesim' }
    end
    config.add_search_field 'license' do |field|
      field.solr_local_parameters = { qf: 'license_tesim', pf: 'license_tesim' }
    end
    config.add_search_field 'all_text' do |field|
      field.solr_local_parameters = { qf: 'all_text_tsimv', pf: 'all_text_tsimv' }
    end
  end

  # Keep search, facet, and "start over" links within the Digital Stacks
  # catalog instead of Blacklight's hard-coded search_catalog_url
  def search_action_url(options = {})
    search_digitalstacks_catalog_url(options.except(:controller, :action))
  end
end
