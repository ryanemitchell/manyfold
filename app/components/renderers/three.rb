# frozen_string_literal: true

module Components::Renderers
  class Three < Components::Renderers::Base
    include Phlex::Rails::Helpers::NumberToHumanSize

    register_value_helper :vite_asset_url

    BED_SIZES = [220, 256, 350].freeze
    DEFAULT_BED_SIZE = 256

    def self.supports?(file)
      FileHandlers::Three.can_load? file&.mime_type
    end

    def before_template
      @settings = current_user&.renderer_settings || SiteSettings::UserDefaults::RENDERER
      @loading_bar_position_classes = @file.has_render? ?
        "btn-sm mt-3 translate-middle-x translate-top" :
        "top-50 translate-middle"
    end

    def view_template
      url = model_model_file_path(@file.model, @file, format: @file.extension, derivative: :render) if @file.has_render?
      div class: "card border-0 square-area", data: {turbo_permanent: true} do
        if url
          div class: "card-img-top card-img-top-background", style: "background-image: url(#{url})"
          img src: url, class: "card-img-top image-preview", alt: @file.name
        end
        canvas id: "preview-file-#{@file.to_param}",
          class: "object-preview position-absolute",
          tabindex: "0",
          data: {
            controller: "renderer",
            preview_url: model_model_file_raw_path(@file.model, @file.filename),
            worker_url: vite_asset_url("offscreen_renderer.ts"),
            format: @file.extension,
            y_up: @file.y_up.to_s,
            grid_size_x: @settings["grid_width"],
            grid_size_z: @settings["grid_depth"],
            show_grid: @settings["show_grid"].to_s,
            enable_pan_zoom: @settings["enable_pan_zoom"].to_s,
            background_colour: @settings["background_colour"],
            object_colour: @settings["object_colour"],
            render_style: @settings["render_style"],
            auto_load: ((@file.size || 9_999_999.megabytes) < (@settings["auto_load_max_size"] || 9_999_999).megabytes) ? "true" : "false"
          }
        div class: "p-0 btn btn-secondary load-progress object-preview-progress position-absolute start-50 #{@loading_bar_position_classes}", role: "presentation" do
          div class: "progress-bar bg-info progress-bar-animated progress-bar-striped", role: "progressbar", style: "width: 0%; height: 100%",
            aria_label: "Loading progress", aria_valuenow: "0", aria_valuemin: "0", aria_valuemax: "100"
          span class: "progress-label position-absolute top-50 start-50 translate-middle", role: "button" do
            Icon icon: "badge-3d-fill"
            whitespace
            span { t("renderer.load") }
            whitespace
            span { "(#{number_to_human_size @file.size, precision: 2})" }
          end
        end
        viewer_controls if @derivative.nil?
      end
    end

    private

    # Overlay shown on the full viewer only (not card previews); revealed by
    # ObjectPreview once the model has loaded.
    def viewer_controls
      div class: "viewer-controls position-absolute top-0 end-0 m-2", hidden: true, data: {viewer_controls: ""} do
        button type: "button", class: "btn btn-sm btn-secondary", aria_pressed: "false",
          title: t("renderer.controls.bed_grid"), data: {viewer_action: "grid"} do
          Icon icon: "grid-3x3", role: "presentation"
          span(class: "visually-hidden") { t("renderer.controls.bed_grid") }
        end
        select class: "form-select form-select-sm w-auto", aria_label: t("renderer.controls.bed_size"),
          title: t("renderer.controls.bed_size"), data: {viewer_action: "bed_size"} do
          BED_SIZES.each do |size|
            option(value: size, selected: size == DEFAULT_BED_SIZE) { "#{size} mm" }
          end
        end
        button type: "button", class: "btn btn-sm btn-secondary", aria_pressed: "false",
          title: t("renderer.controls.auto_rotate"), data: {viewer_action: "rotate"} do
          Icon icon: "arrow-repeat", role: "presentation"
          span(class: "visually-hidden") { t("renderer.controls.auto_rotate") }
        end
      end
    end
  end
end
