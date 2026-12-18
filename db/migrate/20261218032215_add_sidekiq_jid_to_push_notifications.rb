class AddSidekiqJidToPushNotifications < ActiveRecord::Migration[7.1]
  def change
    add_column :push_notifications, :sidekiq_jid, :string
  end
end
