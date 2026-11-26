class AddCreditMarkerPatternToImportFormats < ActiveRecord::Migration[8.1]
  def change
    add_column :import_formats, :credit_marker_pattern, :text
  end
end
