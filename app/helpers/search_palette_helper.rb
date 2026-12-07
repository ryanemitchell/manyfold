module SearchPaletteHelper
  # Upper bound per type so the embedded index can't balloon on a large library.
  SEARCH_PALETTE_LIMIT = 1000

  # Client-side index for the Cmd+K quick search palette. Embedded in the page
  # (no endpoint); respects policy scopes so users only see what they could browse.
  def search_palette_index
    models = policy_scope(Model)
    models = models.where(sensitive: false) if current_user&.sensitive_content_handling == "hide"
    {
      models: search_palette_entries(models) { |id| model_path(id) },
      collections: search_palette_entries(policy_scope(Collection)) { |id| collection_path(id) },
      creators: search_palette_entries(policy_scope(Creator)) { |id| creator_path(id) }
    }
  end

  private

  def search_palette_entries(scope)
    table = scope.arel_table # qualified columns: policy scopes may join permission tables
    scope.order(table[:name]).limit(SEARCH_PALETTE_LIMIT)
      .pluck(table[:name], table[:public_id]).uniq.map do |name, public_id|
        {name: name, path: yield(public_id)}
      end
  end
end
