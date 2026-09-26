class CreateCategoryRules < ActiveRecord::Migration[8.1]
  def change
    create_table :category_rules do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :category, null: false, foreign_key: true
      t.string :pattern, null: false

      t.timestamps
    end

    add_index :category_rules, "user_id, lower(pattern)", unique: true, name: "index_category_rules_on_user_id_and_lower_pattern"
  end
end
