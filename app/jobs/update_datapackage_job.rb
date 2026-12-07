class UpdateDatapackageJob < ApplicationJob
  queue_as :default
  unique :until_executed

  def perform(model_id)
    model = Model.find(model_id)
    file = model.model_files.find_or_initialize_by(filename: "datapackage.json")
    document = DataPackage::ModelSerializer.new(model).serialize.stringify_keys
    # Carry over x-* extension keys (e.g. "x-model-importer") from the existing
    # file; serializer-owned keys always win.
    preserved_extension_keys(file).each { |key, value| document[key] = value unless document.key?(key) }
    file.update!(attachment: ModelFileUploader.upload(
      StringIO.new(
        JSON.pretty_generate(document)
      ),
      :cache
    ))
  end

  private

  def preserved_extension_keys(file)
    return {} unless file.persisted? && file.attachment
    existing = JSON.parse(file.attachment.read)
    return {} unless existing.is_a?(Hash)
    existing.select { |key, _| key.to_s.start_with?("x-") }
  rescue => e
    Rails.logger.warn("UpdateDatapackageJob: could not preserve x-* keys for model file #{file.id.inspect}: #{e.class}: #{e.message}")
    {}
  end
end
