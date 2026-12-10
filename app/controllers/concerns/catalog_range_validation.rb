# frozen_string_literal: true

module CatalogRangeValidation
  extend ActiveSupport::Concern

  included do
    before_action :validate_catalog_ranges, only: :index
    before_action :validate_distribution_range, only: :range_limit
  end

  private

  def validate_catalog_ranges
    return unless params.key?(:range)

    ranges = params[:range]
    invalid_fields = {}
    if ranges.is_a?(ActionController::Parameters)
      ranges.each_pair do |field, bounds|
        config = blacklight_config.facet_fields[field]
        if field.start_with?('-') && blacklight_config.facet_fields[field.delete_prefix('-')]&.range
          invalid_fields[field] = :invalid_year unless bounds.is_a?(Array) && bounds.all? { |value| value.is_a?(String) }
          next
        end
        error = config&.range ? range_validation_error(bounds, config) : :invalid_year
        invalid_fields[field] = error if error
      end
      return if invalid_fields.empty?
    end

    search_params = params.to_unsafe_h.except('controller', 'action')
    if invalid_fields.any?
      invalid_fields.each_key { |field| search_params['range'].delete(field) }
      search_params.delete('range') if search_params['range'].empty?
    else
      search_params.delete('range')
    end
    search_params.delete('page')
    message = I18n.t("catalog.range_validation.#{invalid_fields.values.first || :invalid_year}")
    redirect_to search_action_path(search_params.symbolize_keys), alert: message
  end

  def validate_distribution_range
    config = blacklight_config.facet_fields[params[:range_field]]
    return unless config&.range

    bounds = ActionController::Parameters.new(begin: params[:range_start], end: params[:range_end])
    error = range_validation_error(bounds, config, required: true)
    render plain: I18n.t("catalog.range_validation.#{error}"), status: :unprocessable_entity if error
  end

  def range_validation_error(bounds, config, required: false)
    return :invalid_year unless bounds.is_a?(ActionController::Parameters)

    years = %w[begin end].map do |key|
      value = bounds[key]
      next if !required && (value.nil? || value == '')
      return :invalid_year unless value.is_a?(String) && value.match?(/\A[+-]?\d+\z/)

      year = value.to_i
      return :invalid_year unless year.between?(config.range_config[:min_value], config.range_config[:max_value])

      year
    end
    :reversed if years.all? && years.first > years.last
  end
end
