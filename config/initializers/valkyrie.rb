# frozen_string_literal: true

Valkyrie::MetadataAdapter.register(
  Valkyrie::Persistence::Postgres::MetadataAdapter.new,
  :pg_metadata
)

Valkyrie::StorageAdapter.register(
  Valkyrie::Storage::VersionedDisk.new(
    base_path: ENV.fetch('HYRAX_STORAGE_PATH') { Rails.root.join('storage', 'files') },
    file_mover: FileUtils.method(:cp)
  ),
  :versioned_disk_storage
)

Valkyrie.config.metadata_adapter = :pg_metadata
Valkyrie.config.storage_adapter = :versioned_disk_storage
Valkyrie.config.indexing_adapter = :solr_index
