require 'sidekiq/web'

Rails.application.routes.draw do
  root 'landing_page#index'

  mount Bulkrax::Engine, at: '/'
  concern :iiif_search, BlacklightIiifSearch::Routes.new
  mount Riiif::Engine => 'images', :as => :riiif if Hyrax.config.iiif_image_server?

  mount Blacklight::Engine => '/'

  concern :searchable, Blacklight::Routes::Searchable.new
  concern :range_searchable, BlacklightRangeLimit::Routes::RangeSearchable.new

  namespace :digitalstacks do
    resource :catalog, only: [:index], controller: 'catalog' do
      concerns :searchable
      concerns :range_searchable
    end
  end

  namespace :scholarspace do
    resource :catalog, only: [:index], controller: 'catalog' do
      concerns :searchable
      concerns :range_searchable
    end
  end

  match '/scholarspace/catalog', to: 'scholarspace/catalog#index',
        via: [:get, :post], as: :search_catalog
  get '/scholarspace/catalog/opensearch', to: 'scholarspace/catalog#opensearch',
      as: :opensearch_catalog

  devise_for :users
  mount Hydra::RoleManagement::Engine => '/'
  mount Sidekiq::Web => '/sidekiq'
  mount Qa::Engine => '/authorities'
  resources :welcome, only: 'index'
  get '/concern/:work_type/:id/deep_search', to: 'deep_search#deep_search'
  get '/up', to: proc { [200, { 'Content-Type' => 'text/plain' }, ['ok']] }
  mount Hyrax::Engine, at: '/'
  get '/scholarspace', to: 'scholarspace/homepage#index'
  get '/digitalstacks', to: 'digitalstacks/homepage#index'
  curation_concerns_basic_routes
  concern :exportable, Blacklight::Routes::Exportable.new

  resources :solr_documents,
            only: [:show],
            path: '/catalog',
            controller: 'catalog' do
    concerns :exportable
    concerns :iiif_search
  end

  resources :bookmarks do
    concerns :exportable

    collection { delete 'clear' }
  end
end
