# frozen_string_literal: true
module HyraxHelper
  include ::BlacklightHelper
  include Hyrax::BlacklightOverride
  include Hyrax::HyraxHelperBehavior

  def controller_tracking_method
    return super unless repository_site && controller.is_a?(Hydra::Catalog)

    "track_#{repository_site}_catalog_path"
  end

  def link_to_facet(item, field)
    return super unless repository_site

    link_to(item, repository_catalog_path(search_state.add_facet_params_and_redirect(field, item)))
  end

  def link_to_field(name, value, label = nil, facet_hash = {})
    return super unless repository_site

    search_params = name.present? ? { search_field: name, q: "\"#{value}\"" } : {}
    state = search_state_with_facets(search_params, facet_hash)
    link_to(label || value, repository_catalog_path(state))
  end
end
