class CreateTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :transactions do |t|
      t.references :account, null: false, foreign_key: true, index: false
      t.references :import, null: false, foreign_key: true
      t.references :category, foreign_key: true
      t.string :category_source
      t.date :occurred_on, null: false
      t.date :reference_month, null: false, index: true
      t.string :description, null: false
      t.bigint :amount_cents, null: false
      t.string :external_id

      t.timestamps
    end

    add_index :transactions, %i[account_id external_id], unique: true
  end
end
