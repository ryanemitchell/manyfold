# frozen_string_literal: true

# Read-only client for a Spoolman instance (filament/spool registry).
# Base URL comes from ENV["SPOOLMAN_URL"]; nothing is written back and no data
# is persisted beyond a short Rails.cache entry.
class SpoolmanService
  class Error < StandardError; end

  CACHE_KEY = "spoolman/filaments/v1"
  CACHE_TTL = 60.seconds
  OPEN_TIMEOUT = 2
  READ_TIMEOUT = 5

  Filament = Data.define(:id, :name, :vendor, :material, :extruder_temp, :bed_temp, :comment, :spool_count, :remaining_weight)

  def self.configured?
    ENV["SPOOLMAN_URL"].present?
  end

  def initialize(base_url: ENV["SPOOLMAN_URL"])
    @base_url = base_url.to_s.chomp("/")
  end

  # Returns an array of Filament, sorted by vendor then name.
  # Raises SpoolmanService::Error on any network, HTTP or parse failure.
  # Only successful fetches are cached (an exception inside fetch skips the write);
  # the cache holds the raw JSON so it never depends on Ruby class layout.
  def filaments
    raw = Rails.cache.fetch([CACHE_KEY, @base_url], expires_in: CACHE_TTL) do
      {"filament" => get("filament"), "spool" => get("spool")}
    end
    build(raw["filament"], raw["spool"])
  end

  private

  def build(filaments, spools)
    raise Error, "unexpected filament payload" unless filaments.is_a?(Array)
    raise Error, "unexpected spool payload" unless spools.is_a?(Array)

    active = spools.select { |s| s.is_a?(Hash) && !s["archived"] }
    by_filament = active.group_by { |s| s["filament"].is_a?(Hash) ? s["filament"]["id"] : nil }

    filaments.filter_map do |f|
      next unless f.is_a?(Hash)
      spools_for = by_filament.fetch(f["id"], [])
      Filament.new(
        id: f["id"],
        name: f["name"].presence,
        vendor: f.dig("vendor", "name").presence,
        material: f["material"].presence,
        extruder_temp: f["settings_extruder_temp"],
        bed_temp: f["settings_bed_temp"],
        comment: f["comment"].presence,
        spool_count: spools_for.size,
        remaining_weight: spools_for.sum { |s| s["remaining_weight"].to_f }
      )
    end.sort_by { |f| [f.vendor.to_s.downcase, f.name.to_s.downcase] }
  end

  def get(resource)
    response = connection.get("#{@base_url}/api/v1/#{resource}")
    raise Error, "HTTP #{response.status} from Spoolman /#{resource}" unless response.status == 200
    JSON.parse(response.body)
  rescue Faraday::Error, JSON::ParserError, URI::Error, ArgumentError => e
    raise Error, "#{e.class}: #{e.message}"
  end

  def connection
    Faraday.new(request: {open_timeout: OPEN_TIMEOUT, timeout: READ_TIMEOUT}) do
      it.headers["Accept"] = "application/json"
    end
  end
end
