class Import < ApplicationRecord
  class InvalidTransition < StandardError; end

  ALLOWED_EXTENSIONS = %w[csv pdf].freeze
  MAX_FILE_SIZE = 5.megabytes
  STALE_AFTER = 30.minutes
  ABANDONED = "Processamento interrompido. Envie o arquivo de novo.".freeze

  belongs_to :user
  belongs_to :account, optional: true
  has_one_attached :file
  has_many :transactions, dependent: :delete_all
  has_one :notification

  enum :status, { pending: "pending", processing: "processing", completed: "completed", failed: "failed" },
       default: "pending"

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :stale, -> { where(status: %i[pending processing], updated_at: ...STALE_AFTER.ago) }

  normalizes :new_account_name, with: ->(name) { name.strip }

  validates :file, presence: true
  validate :file_extension_and_size
  validate :account_belongs_to_user
  validates :new_account_name, presence: true, on: :create, if: -> { account.nil? }
  validate :new_account_name_available, on: :create, if: -> { account.nil? && user && new_account_name.present? }
  validate :generation_available, on: :create, if: -> { account.nil? }

  def deletable? = completed? || failed?

  def account_name = account&.name || new_account_name

  def status_label
    if processing? && account.nil?
      I18n.t("generating", scope: "imports.statuses")
    else
      I18n.t(status, scope: "imports.statuses")
    end
  end

  def start
    if pending?
      update!(status: :processing)
    else
      raise InvalidTransition
    end
  end

  def complete(imported:, skipped:, mismatch_cents:)
    if processing?
      update!(status: :completed, imported_count: imported, skipped_count: skipped, total_mismatch_cents: mismatch_cents)
    else
      raise InvalidTransition
    end
  end

  def mark_failed(message)
    if processing?
      update!(status: :failed, error_message: message)
    else
      raise InvalidTransition
    end
  end

  def abandon
    if pending? || processing?
      update!(status: :failed, error_message: ABANDONED)
    else
      raise InvalidTransition
    end
  end

  private
    def file_extension_and_size
      return unless file.attached?

      extension = file.filename.extension_without_delimiter.downcase

      if !ALLOWED_EXTENSIONS.include?(extension)
        errors.add(:file, "Envie um arquivo .csv ou .pdf")
      elsif file.byte_size > MAX_FILE_SIZE
        errors.add(:file, "Arquivo maior que 5 MB")
      end
    end

    def account_belongs_to_user
      errors.add(:account_id, :invalid) if account && account.user_id != user_id
    end

    def new_account_name_available
      if name_taken?(user.accounts)
        errors.add(:new_account_name, "Nome já em uso")
      end
    end

    def generation_available
      if !ImportFormats::Generation.available?
        errors.add(:new_account_name, "Importação com IA indisponível: nenhum modelo configurado")
      end
    end

    def name_taken?(records) = records.exists?([ "lower(name) = ?", new_account_name.downcase ])
end
