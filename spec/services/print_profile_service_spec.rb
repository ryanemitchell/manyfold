require "rails_helper"

RSpec.describe PrintProfileService do
  let(:document) do
    {
      "title" => "Thing",
      "links" => [
        {"path" => "https://example.com/other", "text" => "Elsewhere"},
        {"path" => "https://makerworld.com/en/models/12345", "text" => "MakerWorld source page"}
      ],
      "x-model-importer" => {
        "source" => "makerworld",
        "profile" => {
          "title" => "0.2mm PLA",
          "printer" => "Bambu Lab H2S",
          "nozzle_mm" => 0.4,
          "layer_height_mm" => 0.2,
          "walls" => 3,
          "infill_percent" => 15,
          "plates" => 2,
          "filaments" => [{"type" => "PLA", "grams" => 42.5}, {"type" => "PETG"}],
          "print_seconds" => 12300
        }
      }
    }
  end

  it "extracts the profile fields" do
    data = described_class.extract(document)
    expect(data).to include("title" => "0.2mm PLA", "printer" => "Bambu Lab H2S", "walls" => 3, "plates" => 2, "print_seconds" => 12300)
  end

  it "extracts filaments, omitting missing grams" do
    expect(described_class.extract(document)["filaments"]).to eq [{"type" => "PLA", "grams" => 42.5}, {"type" => "PETG"}]
  end

  it "finds the makerworld source link" do
    expect(described_class.extract(document)["source_url"]).to eq "https://makerworld.com/en/models/12345"
  end

  it "omits absent values" do
    document["x-model-importer"]["profile"] = {"title" => "Only title"}
    expect(described_class.extract(document).keys).to contain_exactly("title", "source_url")
  end

  it "returns nil without an importer block" do
    expect(described_class.extract(document.except("x-model-importer"))).to be_nil
  end

  it "returns nil for a non-hash document" do
    expect(described_class.extract([])).to be_nil
  end

  it "ignores non-http links" do
    document["links"] = [{"path" => "javascript:alert(1)", "text" => "makerworld"}]
    expect(described_class.extract(document)["source_url"]).to be_nil
  end

  it "returns nil from #profile when the model has no datapackage on disk" do
    model = create(:model)
    expect(described_class.new(model).profile).to be_nil
  end
end
