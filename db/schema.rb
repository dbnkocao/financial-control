# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_06_000001) do
  create_table "accounts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "import_format_id", null: false
    t.index "user_id, lower(name)", name: "index_accounts_on_user_id_and_lower_name", unique: true
    t.index ["import_format_id"], name: "index_accounts_on_import_format_id"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "parent_id"
    t.index "user_id, lower(name)", name: "index_categories_on_user_id_and_lower_name", unique: true
    t.index ["parent_id"], name: "index_categories_on_parent_id"
  end

  create_table "category_rules", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "category_id", null: false
    t.string "pattern", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "user_id, lower(pattern)", name: "index_category_rules_on_user_id_and_lower_pattern", unique: true
    t.index ["category_id"], name: "index_category_rules_on_category_id"
  end

  create_table "email_confirmations", force: :cascade do |t|
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_email_confirmations_on_user_id", unique: true
  end

  create_table "import_formats", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "file_type", null: false
    t.string "identification_text"
    t.string "csv_header"
    t.string "date_column"
    t.string "amount_column"
    t.string "description_column"
    t.string "identifier_column"
    t.text "due_date_pattern"
    t.text "section_pattern"
    t.text "candidate_pattern"
    t.text "line_pattern"
    t.string "date_format"
    t.string "amount_format", null: false
    t.string "sign", null: false
    t.text "printed_total_pattern"
    t.string "total_excluded_prefix"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "credit_marker_pattern"
    t.index "user_id, lower(name)", name: "index_import_formats_on_user_id_and_lower_name", unique: true
  end

  create_table "imports", force: :cascade do |t|
    t.integer "account_id"
    t.string "status", default: "pending", null: false
    t.date "statement_due_on"
    t.integer "imported_count", default: 0, null: false
    t.integer "skipped_count", default: 0, null: false
    t.bigint "total_mismatch_cents"
    t.string "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.string "new_account_name"
    t.index ["account_id", "statement_due_on"], name: "index_imports_one_completed_statement", unique: true, where: "status = 'completed'"
    t.index ["account_id"], name: "index_imports_on_account_id"
    t.index ["user_id"], name: "index_imports_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "import_id", null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["import_id"], name: "index_notifications_on_import_id", unique: true
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "transactions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "import_id", null: false
    t.integer "category_id"
    t.string "category_source"
    t.date "occurred_on", null: false
    t.date "reference_month", null: false
    t.string "description", null: false
    t.bigint "amount_cents", null: false
    t.string "external_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "searchable_description", null: false
    t.index ["account_id", "external_id"], name: "index_transactions_on_account_id_and_external_id", unique: true
    t.index ["category_id"], name: "index_transactions_on_category_id"
    t.index ["import_id"], name: "index_transactions_on_import_id"
    t.index ["reference_month"], name: "index_transactions_on_reference_month"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "accounts", "import_formats"
  add_foreign_key "accounts", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "categories", "categories", column: "parent_id"
  add_foreign_key "categories", "users"
  add_foreign_key "category_rules", "categories"
  add_foreign_key "category_rules", "users"
  add_foreign_key "email_confirmations", "users"
  add_foreign_key "import_formats", "users"
  add_foreign_key "imports", "accounts"
  add_foreign_key "imports", "users"
  add_foreign_key "notifications", "imports", on_delete: :cascade
  add_foreign_key "notifications", "users", on_delete: :cascade
  add_foreign_key "sessions", "users"
  add_foreign_key "transactions", "accounts"
  add_foreign_key "transactions", "categories"
  add_foreign_key "transactions", "imports"
end
