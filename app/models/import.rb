class Import < ApplicationRecord
  class InvalidTransition < StandardError; end

  ALLOWED_EXTENSIONS = %w[csv pdf].freeze
  MAX_FILE_SIZE = 5.megabytes

  belongs_to :account
  has_one_attached :file
  has_many :transactions, dependent: :delete_all

  enum :status, { pending: "pending", processing: "processing", completed: "completed", failed: "failed" },
       default: "pending"

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  validates :file, presence: true
  validate :file_extension_and_size

  def deletable? = completed? || failed?

  def status_label = I18n.t(status, scope: "imports.statuses")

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
end
