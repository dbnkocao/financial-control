class User < ApplicationRecord
  COMMON_PASSWORDS = Rails.root.join("config/common_passwords.txt").readlines(chomp: true).to_set.freeze
  EMAIL_CONFIRMATION_EXPIRES_IN = 2.days

  has_secure_password
  has_one :email_confirmation, dependent: :destroy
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
  validate :password_strength, if: -> { password.present? }
  validates :password_confirmation, presence: true, on: :create

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  generates_token_for :email_confirmation, expires_in: EMAIL_CONFIRMATION_EXPIRES_IN do
    email_address
  end

  def confirmed? = email_confirmation.present?

  def confirm = email_confirmation || create_email_confirmation!

  def email_address_matches?(value) = email_address == User.normalize_value_for(:email_address, value.to_s)

  private
    def password_strength
      normalized = password.downcase
      errors.add(:password, :missing_letter) unless password.match?(/[[:alpha:]]/)
      errors.add(:password, :missing_special_character) unless password.match?(/[^[:alnum:]]/)
      errors.add(:password, :common) if COMMON_PASSWORDS.include?(normalized)
      errors.add(:password, :contains_email) if contains_email_local_part?(normalized)
    end

    def contains_email_local_part?(value)
      local_part = email_address.to_s.split("@").first.to_s
      local_part.length >= 3 && value.include?(local_part)
    end
end
