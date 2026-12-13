defmodule Spin.Events.Event do
  use Ecto.Schema
  import Ecto.Changeset

  @code_alphabet ~w(A B C D E F G H J K L M N P Q R S T U V W X Y Z 2 3 4 5 6 7 8 9)
  @code_length 6
  @duration_min 2_000
  @duration_max 20_000

  schema "events" do
    field :title, :string
    field :code, :string
    field :description, :string
    field :registration_open, :boolean, default: true
    field :allow_rename, :boolean, default: true
    field :spin_duration, :integer, default: 6_000

    belongs_to :host, Spin.Accounts.User
    has_many :participants, Spin.Events.Participant
    has_many :winners, Spin.Events.Winner

    timestamps(type: :utc_datetime)
  end

  def create_changeset(event, attrs) do
    event
    |> cast(attrs, [:title, :description])
    |> update_change(:title, &String.trim/1)
    |> update_change(:description, &String.trim/1)
    |> validate_required([:title])
    |> validate_length(:title, min: 3, max: 80)
    |> validate_length(:description, max: 240)
    |> unique_constraint(:code)
  end

  def settings_changeset(event, attrs) do
    event
    |> cast(attrs, [:registration_open, :allow_rename, :spin_duration])
    |> validate_number(:spin_duration,
      greater_than_or_equal_to: @duration_min,
      less_than_or_equal_to: @duration_max
    )
  end

  def generate_code do
    Enum.map_join(1..@code_length, fn _ -> Enum.random(@code_alphabet) end)
  end
end
