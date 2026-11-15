class AddUserAndNewAccountNameToImports < ActiveRecord::Migration[8.1]
  def up
    add_reference :imports, :user, foreign_key: true
    execute "UPDATE imports SET user_id = accounts.user_id FROM accounts WHERE accounts.id = imports.account_id"
    change_column_null :imports, :user_id, false
    change_column_null :imports, :account_id, true
    add_column :imports, :new_account_name, :string
  end

  def down
    execute "DELETE FROM imports WHERE account_id IS NULL"
    remove_column :imports, :new_account_name
    change_column_null :imports, :account_id, false
    remove_reference :imports, :user, foreign_key: true
  end
end
