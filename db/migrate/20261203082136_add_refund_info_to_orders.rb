class AddRefundInfoToOrders < ActiveRecord::Migration[7.1]
  def change
    add_column :orders, :refund_state, :boolean, :default => false
    add_column :orders, :refund_user, :string
    add_column :orders, :refund_at, :datetime
  end
end
