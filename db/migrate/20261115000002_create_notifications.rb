class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :import, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.datetime :read_at
      t.timestamps
    end

    add_index :notifications, %i[user_id read_at]
  end
end
