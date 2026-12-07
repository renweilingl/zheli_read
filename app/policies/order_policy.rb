class OrderPolicy < ApplicationPolicy
  def index?
    user.operator? || user.super_admin? || user.finance?
  end
  
  def new?
    create?
  end
  
  def create?
    user.operator? || user.super_admin? || user.finance?
  end
  
  def edit?
    update?
  end
  
  def update?
    user.operator? || user.super_admin? || user.finance?
  end
  
  def destroy?
    user.operator? || user.super_admin? || user.finance?
  end

  def refund?
    user.finance? || user.super_admin? || user.operator?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
