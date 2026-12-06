class CreateEmailConfirmations < ActiveRecord::Migration[8.1]
  def up
    create_table :email_confirmations do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.timestamps
    end

    execute <<~SQL
      INSERT INTO email_confirmations (user_id, created_at, updated_at)
      SELECT id, created_at, created_at FROM users
    SQL
  end

  def down
    drop_table :email_confirmations
  end
end
