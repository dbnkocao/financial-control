class CreateImportFormats < ActiveRecord::Migration[8.1]
  def change
    create_table :import_formats do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :file_type, null: false
      t.string :identification_text
      t.string :csv_header
      t.string :date_column
      t.string :amount_column
      t.string :description_column
      t.string :identifier_column
      t.text :due_date_pattern
      t.text :section_pattern
      t.text :candidate_pattern
      t.text :line_pattern
      t.string :date_format
      t.string :amount_format, null: false
      t.string :sign, null: false
      t.text :printed_total_pattern
      t.string :total_excluded_prefix

      t.timestamps
    end

    add_index :import_formats, "user_id, lower(name)", unique: true, name: "index_import_formats_on_user_id_and_lower_name"
  end
end
