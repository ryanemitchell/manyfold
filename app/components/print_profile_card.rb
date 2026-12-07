# frozen_string_literal: true

class Components::PrintProfileCard < Components::Base
  include Phlex::Rails::Helpers::LinkTo

  def initialize(model:)
    @model = model
  end

  def render?
    @profile ||= PrintProfileService.new(@model).profile
    @profile.present?
  end

  def view_template
    Card title: t("components.print_profile_card.title"), variant: :secondary do
      dl class: "row mb-0 small" do
        row :profile, @profile["title"]
        row :printer, @profile["printer"]
        row :nozzle, @profile["nozzle_mm"]
        row :layer_height, @profile["layer_height_mm"]
        row :walls, @profile["walls"]
        row :infill, @profile["infill_percent"]
        row :plates, @profile["plates"]
        if @profile["filaments"].present?
          dt(class: "col-6") { t("components.print_profile_card.filament") }
          dd(class: "col-6") do
            @profile["filaments"].each do |f|
              div { [f["type"], (f["grams"].present? ? "#{f["grams"]} g" : nil)].compact.join(" · ") }
            end
          end
        end
        row :print_time, humanize_seconds(@profile["print_seconds"])
        if @profile["source_url"].present?
          dt(class: "col-6") { t("components.print_profile_card.source") }
          dd(class: "col-6 text-truncate") do
            link_to t("components.print_profile_card.source_link"), @profile["source_url"], target: "_blank", rel: "noreferrer noopener"
          end
        end
      end
    end
  end

  private

  # i18n-tasks-use t("components.print_profile_card.profile")
  # i18n-tasks-use t("components.print_profile_card.printer")
  # i18n-tasks-use t("components.print_profile_card.nozzle")
  # i18n-tasks-use t("components.print_profile_card.layer_height")
  # i18n-tasks-use t("components.print_profile_card.walls")
  # i18n-tasks-use t("components.print_profile_card.infill")
  # i18n-tasks-use t("components.print_profile_card.plates")
  # i18n-tasks-use t("components.print_profile_card.print_time")
  def row(key, value)
    return if value.blank?
    dt(class: "col-6") { t("components.print_profile_card.#{key}") }
    dd(class: "col-6") { value.to_s }
  end

  def humanize_seconds(seconds)
    return nil unless seconds.is_a?(Integer) && seconds > 0
    hours, rem = seconds.divmod(3600)
    minutes = rem / 60
    (hours > 0) ? format("%dh %02dm", hours, minutes) : format("%dm", [minutes, 1].max)
  end
end
