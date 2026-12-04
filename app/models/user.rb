class User < ApplicationRecord
  COMMON_PASSWORDS = Rails.root.join("config/common_passwords.txt").readlines(chomp: true).to_set.freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :accounts, dependent: :destroy
  has_many :categories, dependent: :destroy
  has_many :import_formats, dependent: :destroy
  has_many :category_rules
  has_many :imports, dependent: :destroy
  has_many :notifications
  has_many :transactions, through: :accounts

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password, format: { with: /[[:alpha:]]/, message: :missing_letter }, allow_nil: true
  validates :password, format: { with: /[^[:alnum:]]/, message: :missing_special_character }, allow_nil: true
  validate :password_not_guessable, if: -> { password.present? }
  validates :password_confirmation, presence: true, on: :create

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  private
    def password_not_guessable
      normalized = password.downcase
      errors.add(:password, :common) if COMMON_PASSWORDS.include?(normalized)
      errors.add(:password, :contains_email) if contains_email_local_part?(normalized)
    end

    def contains_email_local_part?(value)
      local_part = email_address.to_s.split("@").first.to_s
      local_part.length >= 3 && value.include?(local_part)
    end
end
