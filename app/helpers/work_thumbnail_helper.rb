# frozen_string_literal: true

# Builds props for the WorkThumbnail React component, which renders a work's
# representative thumbnail on the catalog and homepage.
module WorkThumbnailHelper
  def work_thumbnail_props(document)
    {
      thumbnailUrl: representative_work_thumbnail_path(document),
      workUrl: work_thumbnail_work_path(document),
      altText: thumbnail_alt_text_for(document)
    }
  end

  def representative_work_thumbnail_path(document)
    Rails.cache.fetch(representative_work_thumbnail_cache_key(document)) do
      work = Hyrax.query_service.find_by(id: document.id)
      Resolvers::ThumbnailResolver.new.representative_thumbnail_path_for_work(work: work)
    end
  rescue StandardError
    nil
  end

  private

  def representative_work_thumbnail_cache_key(document)
    ['work-thumbnail', document.id, document['system_modified_dtsi'].to_s].join(':')
  end

  def work_thumbnail_work_path(document)
    url_for(url_for_document(document))
  rescue StandardError
    nil
  end
end
