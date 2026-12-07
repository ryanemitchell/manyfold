# frozen_string_literal: true

# Read-only window onto Spoolman. No local model, so no Pundit scope to apply.
class FilamentsController < ApplicationController
  def index
    skip_policy_scope
    state, filaments = load_filaments
    respond_to do |format|
      format.html { render Views::Filaments::Index.new(state: state, filaments: filaments) }
    end
  end

  private

  def load_filaments
    return [:not_configured, []] unless SpoolmanService.configured?
    [:ok, SpoolmanService.new.filaments]
  rescue => e # any failure (network, HTTP, JSON, cache) degrades to the unreachable state, never a 500
    Rails.logger.warn("Spoolman unreachable: #{e.class}: #{e.message}")
    [:unreachable, []]
  end
end
