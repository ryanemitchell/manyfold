# frozen_string_literal: true

class Components::ModelCard < Components::Base
  include Phlex::Rails::Helpers::ImageTag
  include Phlex::Rails::Helpers::Sanitize
  include Phlex::Rails::Helpers::LinkTo
  include Phlex::Rails::Helpers::TurboStreamFrom
  include Phlex::Rails::Helpers::NumberToHumanSize

  register_output_helper :server_indicator
  register_value_helper :policy
  register_value_helper :license_label

  def initialize(model:)
    @model = model
    @actor = @model.fedipub_actor
  end

  def before_template
    @editable = policy(@model).edit?
  end

  def view_template
    div class: "col mb-3" do
      turbo_stream_from @model
      div class: "card preview-card" do
        div(class: "card-header position-absolute w-100 top-0 z-3 bg-body-secondary text-secondary-emphasis opacity-75") { server_indicator @model } if @model.remote?
        div class: "position-relative" do
          PreviewFrame(object: @model)
          quick_actions
        end
        div(class: "card-body") do
          info_row
          stats_row
        end
        actions
      end
    end
  end

  private

  def title
    div class: "card-title" do
      @editable ? EditableSpan(fieldname: "model[name]", path: model_path(@model), text: @model.name) : span { @model.name }
      if @model.sensitive
        whitespace
        Icon(icon: "explicit", label: Model.human_attribute_name(:sensitive))
      end
      whitespace
      AccessIndicator(object: @model)
    end
  end

  def open_button
    if @actor && !@actor.local
      link_to @actor.profile_url, {class: "btn btn-primary btn-sm", "aria-label": translate("components.model_card.open_button.label", name: @actor.name)} do
        span { "⁂" }
        whitespace
        span { t("components.model_card.open_button.text") }
      end
    else
      link_to t("components.model_card.open_button.text"), @model, {class: "btn btn-primary btn-sm", "aria-label": translate("components.model_card.open_button.label", name: @model.name)}
    end
  end

  def credits
    ul class: "list-unstyled" do
      if @actor && !@actor.local
        if (creator = @actor.extensions["attributedTo"])
          li { creator target: creator["url"], name: creator["name"] }
        end
        collections = Array.new(@actor.extensions["context"] || [])
        if collections.any?
          li { collection(target: collections.first["url"], name: collections.first["name"], count: collections.count) }
        end
      else
        li { creator target: @model.creator, name: @model.creator.name } if @model.creator
        li { collection target: @model.collections.first, name: @model.collections.first.name, count: @model.collections.count } if @model.collections.any?
      end
    end
  end

  def creator(target:, name:)
    Icon icon: "person", label: Creator.model_name.human
    whitespace
    link_to name, target, "aria-label": [Creator.model_name.human, name].join(": ")
  end

  def collection(target:, name:, count:)
    Icon icon: "collection", label: Collection.model_name.human
    whitespace
    link_to name, target, "aria-label": [Collection.model_name.human, name].join(": ")
    if count > 1
      whitespace
      span { "+#{count - 1}" }
    end
  end

  def caption
    if (summary = @model.try(:caption) || @actor.extensions&.dig("summary"))
      span class: "card-subtitle text-muted" do
        sanitize summary.split("</p>", 2).first
      end
    end
  end

  def quick_actions
    return if @model.remote?
    div class: "card-quick-actions position-absolute bottom-0 start-0 end-0 p-2 d-flex gap-2 justify-content-end z-3" do
      link_to model_path(@model), class: "btn btn-light btn-sm", "aria-label": translate("components.model_card.open_button.label", name: @model.name) do
        Icon(icon: "box-arrow-up-right", role: "presentation")
        whitespace
        span { t("components.model_card.open_button.text") }
      end
      # The model page has no lists anchor, so this goes to the model page itself
      link_to model_path(@model), class: "btn btn-light btn-sm", "aria-label": translate("components.model_card.lists_button.label", name: @model.name) do
        Icon(icon: "list-ul", role: "presentation")
        whitespace
        span { t("components.model_card.lists_button.text") }
      end
    end
  end

  def stats_row
    # Only use file data that has already been loaded (the model list preloads
    # model_files), so rendering a card never triggers per-card queries
    return if @model.remote? || !@model.model_files.loaded?
    files = @model.model_files.reject { ModelFile::SPECIAL_FILES.include?(it.filename) }
    license = @model.license.presence && license_label(@model.license)
    div class: "card-stats d-flex flex-wrap align-items-center gap-3 mt-2 small text-body-secondary" do
      span do
        Icon(icon: "files", label: ModelFile.model_name.human(count: 100))
        whitespace
        span { files.size.to_s }
      end
      span do
        Icon(icon: "hdd", label: translate("components.model_card.size"))
        whitespace
        span { number_to_human_size(files.sum { it.size.to_i }, precision: 2) }
      end
      if license
        span(class: "badge text-bg-light border text-truncate", title: license) do
          Icon(icon: "card-heading", label: Model.human_attribute_name(:license))
          whitespace
          plain license
        end
      end
    end
  end

  def printed_badge
    return unless @model.printed?
    whitespace
    span(class: "badge text-bg-success", title: I18n.l(@model.printed_at.to_date)) { t("components.model_card.printed") }
  end

  def info_row
    div class: "row" do
      div class: "col" do
        title
        caption
      end
      div class: "col-auto" do
        small do
          credits
        end
      end
    end
  end

  def actions
    div class: "card-footer" do
      div class: "row" do
        div class: "col" do
          open_button
          whitespace
          LikeButton(thing: @model, small: true)
          whitespace
          StatusBadges model: @model
          printed_badge
        end
        div class: "col col-auto" do
          BurgerMenu(small: true) do
            DropdownItem(icon: "pencil", label: t("components.model_card.edit_button.text"), path: edit_model_path(@model), aria_label: translate("components.model_card.edit_button.label", name: @model.name)) if policy(@model).edit?
            DropdownItem(icon: "trash", label: t("components.model_card.delete_button.text"), path: model_path(@model), method: :delete, aria_label: translate("components.model_card.delete_button.label", name: @model.name), confirm: translate("models.destroy.confirm")) if policy(@model).destroy?
            DropdownItem(icon: "flag", label: t("general.report", type: ""), path: new_model_report_path(@model)) if SiteSettings.multiuser_enabled?
          end
        end
      end
    end
  end
end
