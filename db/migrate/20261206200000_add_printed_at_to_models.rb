class AddPrintedAtToModels < ActiveRecord::Migration[8.0]
  def change
    add_column :models, :printed_at, :datetime, null: true
  end
end
