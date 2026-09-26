class CreateImports < ActiveRecord::Migration[8.1]
  def change
    create_table :imports do |t|
      t.references :account, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.date :statement_due_on
      t.integer :imported_count, null: false, default: 0
      t.integer :skipped_count, null: false, default: 0
      t.bigint :total_mismatch_cents
      t.string :error_message

      t.timestamps
    end

    add_index :imports, %i[account_id statement_due_on], unique: true,
              where: "status = 'completed'", name: "index_imports_one_completed_statement"
  end
end
