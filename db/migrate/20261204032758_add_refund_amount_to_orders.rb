class AddRefundAmountToOrders < ActiveRecord::Migration[7.1]
  def change
    add_column :orders, :refund_amount, :float, :default => 0
  end
end
