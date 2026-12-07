# frozen_string_literal: true

module Views::Filaments
  class Index < Views::Base
    # state: :ok, :not_configured or :unreachable
    def initialize(state:, filaments:)
      @state = state
      @filaments = filaments
    end

    def view_template
      PageTitle title: t("views.filaments.index.title")
      case @state
      when :not_configured
        div(class: "alert alert-info") { t("views.filaments.index.not_configured") }
      when :unreachable
        div(class: "alert alert-warning", role: "alert") do
          Icon icon: "exclamation-triangle"
          plain " "
          plain t("views.filaments.index.unreachable")
        end
      else
        p { t("views.filaments.index.description") }
        if @filaments.empty?
          div(class: "alert alert-info") { t("views.filaments.index.empty") }
        else
          filament_table
        end
      end
    end

    private

    def filament_table
      table class: "table table-striped" do
        thead do
          tr do
            th { t("views.filaments.index.name") }
            th { t("views.filaments.index.vendor") }
            th { t("views.filaments.index.material") }
            th { t("views.filaments.index.temperatures") }
            th { t("views.filaments.index.spools") }
            th { t("views.filaments.index.remaining") }
          end
        end
        tbody do
          @filaments.each { filament_row(it) }
        end
      end
    end

    def filament_row(filament)
      tr do
        td do
          div { filament.name || t("views.filaments.index.unnamed") }
          small(class: "text-muted d-block") { filament.comment } if filament.comment
        end
        td { filament.vendor }
        td { filament.material }
        td { temperatures(filament) }
        td { filament.spool_count.to_s }
        td { (filament.spool_count > 0) ? humanize_weight(filament.remaining_weight) : "" }
      end
    end

    def temperatures(filament)
      parts = []
      parts << t("views.filaments.index.nozzle_temp", temp: filament.extruder_temp) if filament.extruder_temp.present?
      parts << t("views.filaments.index.bed_temp", temp: filament.bed_temp) if filament.bed_temp.present?
      parts.join(" · ")
    end

    def humanize_weight(grams)
      if grams >= 1000
        t("views.filaments.index.kilograms", weight: ActiveSupport::NumberHelper.number_to_rounded(grams / 1000.0, precision: 2, strip_insignificant_zeros: true))
      else
        t("views.filaments.index.grams", weight: grams.round)
      end
    end
  end
end
