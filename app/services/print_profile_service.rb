# Reads the print profile written by the model importer into a model's
# datapackage.json ("x-model-importer" block). Returns a plain Hash or nil;
# never raises, so a missing or malformed file can't break the model page.
class PrintProfileService
  FILENAME = "datapackage.json"
  EXTENSION_KEY = "x-model-importer"

  def initialize(model)
    @model = model
  end

  def profile
    library = @model.library
    return nil if library.nil? || @model.path.blank?
    path = File.join(@model.path, FILENAME)
    return nil unless library.has_file?(path)
    mtime = library.file_last_modified(path)
    Rails.cache.fetch(["print_profile", library.id, path, mtime.to_i]) do
      self.class.extract(JSON.parse(read(library, path)))
    end
  rescue => e
    Rails.logger.warn("PrintProfileService: #{e.class}: #{e.message}")
    nil
  end

  def self.extract(document)
    return nil unless document.is_a?(Hash)
    block = document[EXTENSION_KEY]
    return nil unless block.is_a?(Hash)
    raw = block["profile"]
    return nil unless raw.is_a?(Hash)
    data = {
      "title" => raw["title"],
      "printer" => raw["printer"],
      "nozzle_mm" => raw["nozzle_mm"],
      "layer_height_mm" => raw["layer_height_mm"],
      "walls" => raw["walls"],
      "infill_percent" => raw["infill_percent"],
      "plates" => raw["plates"],
      "filaments" => filaments(raw["filaments"]),
      "print_seconds" => Integer(raw["print_seconds"], exception: false),
      "source_url" => source_url(document["links"])
    }.compact_blank
    data.except("source_url").empty? ? nil : data
  end

  def self.filaments(list)
    return [] unless list.is_a?(Array)
    list.filter_map do |f|
      next unless f.is_a?(Hash)
      entry = {"type" => f["type"], "grams" => f["grams"]}.compact_blank
      entry.presence
    end
  end

  # The source URL lives in the top-level "links" array; prefer the entry
  # that points at (or is described as) the MakerWorld source page.
  def self.source_url(links)
    return nil unless links.is_a?(Array)
    candidates = links.select { |l| l.is_a?(Hash) && l["path"].to_s.match?(%r{\Ahttps?://}i) }
    link = candidates.find { |l| "#{l["text"]} #{l["path"]}".match?(/makerworld/i) }
    link&.dig("path")
  end

  private

  def read(library, path)
    io = library.storage.open(path)
    io.read
  ensure
    io&.close
  end
end
