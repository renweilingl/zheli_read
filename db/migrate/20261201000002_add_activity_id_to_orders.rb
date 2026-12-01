# frozen_string_literal: true

class AddActivityIdToOrders < ActiveRecord::Migration[7.1]
  def change
    add_column :orders, :activity_id, :bigint, comment: '活动ID（来自哪个活动页面的下单）'
    add_index :orders, :activity_id
  end
end
