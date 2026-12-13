defmodule Spin.Repo.Migrations.MakeUserEmailOptional do
  use Ecto.Migration

  def up do
    execute "ALTER TABLE users ALTER COLUMN email DROP NOT NULL"
  end

  def down do
    execute """
    DELETE FROM users WHERE email IS NULL
    """

    execute "ALTER TABLE users ALTER COLUMN email SET NOT NULL"
  end
end
