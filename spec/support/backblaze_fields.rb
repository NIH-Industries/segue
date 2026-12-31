# frozen_string_literal: true

# What Backblaze takes for each operation. It refuses anything else, so a made
# up one has to as well.
module BackblazeFields
  TAKEN = {
    "b2_list_buckets" => %w[accountId bucketId bucketName bucketTypes],
    "b2_create_bucket" => %w[accountId bucketName bucketType bucketInfo corsRules lifecycleRules],
    "b2_create_key" => %w[accountId capabilities keyName validDurationInSeconds bucketId namePrefix],
    "b2_list_file_versions" => %w[bucketId startFileName startFileId maxFileCount prefix delimiter],
    "b2_delete_file_version" => %w[fileName fileId bypassGovernance]
  }.freeze
  WANTED = {
    "b2_list_buckets" => %w[accountId],
    "b2_create_bucket" => %w[accountId bucketName bucketType],
    "b2_create_key" => %w[accountId capabilities keyName],
    "b2_list_file_versions" => %w[bucketId],
    "b2_delete_file_version" => %w[fileName fileId]
  }.freeze

  def self.check(operation, body)
    return unless body

    unknown = body.keys - TAKEN.fetch(operation)
    missing = WANTED.fetch(operation) - body.keys
    raise "#{operation} was given #{unknown} and not given #{missing}" if (unknown + missing).any?
  end
end
