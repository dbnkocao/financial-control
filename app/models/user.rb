class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :accounts, dependent: :destroy
  has_many :categories, dependent: :destroy
  has_many :import_formats, dependent: :destroy
  has_many :category_rules
  has_many :imports, dependent: :destroy
  has_many :notifications, dependent: :delete_all
  has_many :transactions, through: :accounts

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password_confirmation, presence: true, on: :create

  normalizes :email_address, with: ->(e) { e.strip.downcase }
end
