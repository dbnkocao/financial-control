class ReplaceAccountsKindWithImportFormat < ActiveRecord::Migration[8.1]
  def change
    add_reference :accounts, :import_format, null: false, foreign_key: true
    remove_column :accounts, :kind, :string, null: false
  end
end
