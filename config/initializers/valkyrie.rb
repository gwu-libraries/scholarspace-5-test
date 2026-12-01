# frozen_string_literal: true

# require "shrine/storage/s3"
# require "valkyrie/storage/shrine"
# require "valkyrie/shrine/checksum/s3"

# database = ENV.fetch("METADATA_DB_NAME", "nurax_pg_metadata")
# Rails.logger.info "Establishing connection to postgresql on: " \
#                   "#{ENV["DB_HOST"]}:#{ENV["DB_PORT"]}.\n" \
#                   "Using database: #{database}."
# connection = Sequel.connect(
#   user: ENV["DB_USERNAME"],
#   password: ENV["DB_PASSWORD"],
#   host: ENV["DB_HOST"],
#   port: ENV["DB_PORT"],
#   database: database,
#   max_connections: ENV.fetch("DB_POOL", 5),
#   pool_timeout: ENV.fetch("DB_TIMEOUT", 5000),
#   adapter: :postgres
# )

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
