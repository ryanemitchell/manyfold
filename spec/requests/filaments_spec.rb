require "rails_helper"

RSpec.describe "/filaments", :after_first_run, :as_member do
  let(:base) { "http://spoolman.example.test:7912" }
  let(:filaments) do
    [
      {id: 1, name: "Matte Black", vendor: {name: "Bambu"}, material: "PLA", settings_extruder_temp: 220, settings_bed_temp: 60, comment: "Tuned: flow 0.98"},
      {id: 2, name: "Clear", vendor: {name: "Sunlu"}, material: "PETG", settings_extruder_temp: nil, settings_bed_temp: nil}
    ]
  end
  let(:spools) do
    [
      {id: 10, filament: {id: 1}, remaining_weight: 800.0, archived: false},
      {id: 11, filament: {id: 1}, remaining_weight: 700.0, archived: false},
      {id: 12, filament: {id: 1}, remaining_weight: 1000.0, archived: true}
    ]
  end

  before { Rails.cache.clear }

  around do |example|
    ClimateControl.modify(SPOOLMAN_URL: spoolman_url) { example.run }
  end

  context "when SPOOLMAN_URL is unset" do
    let(:spoolman_url) { nil }

    it "renders the not-configured state" do
      get filaments_url
      expect(response).to be_successful
      expect(response.body).to include(I18n.t("views.filaments.index.not_configured"))
    end
  end

  context "when Spoolman responds" do
    let(:spoolman_url) { base }

    before do
      stub_request(:get, "#{base}/api/v1/filament").to_return(status: 200, body: filaments.to_json)
      stub_request(:get, "#{base}/api/v1/spool").to_return(status: 200, body: spools.to_json)
    end

    it "lists filaments with spool totals, excluding archived spools" do
      get filaments_url
      expect(response).to be_successful
      expect(response.body).to include("Matte Black", "Bambu", "PLA", "Tuned: flow 0.98", "1.5 kg", "Nozzle 220°C")
      expect(response.body).to include("Clear", "Sunlu", "PETG")
    end

    it "caches the Spoolman data" do
      2.times { get filaments_url }
      expect(a_request(:get, "#{base}/api/v1/filament")).to have_been_made.once
    end
  end

  context "when Spoolman is unreachable" do
    let(:spoolman_url) { base }

    it "renders the unreachable state on connection failure" do
      stub_request(:get, "#{base}/api/v1/filament").to_timeout
      get filaments_url
      expect(response).to be_successful
      expect(response.body).to include(I18n.t("views.filaments.index.unreachable"))
    end

    it "renders the unreachable state on a non-200 response" do
      stub_request(:get, "#{base}/api/v1/filament").to_return(status: 500)
      get filaments_url
      expect(response).to be_successful
      expect(response.body).to include(I18n.t("views.filaments.index.unreachable"))
    end

    it "renders the unreachable state on bad JSON" do
      stub_request(:get, "#{base}/api/v1/filament").to_return(status: 200, body: "<html>")
      get filaments_url
      expect(response).to be_successful
      expect(response.body).to include(I18n.t("views.filaments.index.unreachable"))
    end
  end
end
