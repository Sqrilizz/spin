defmodule Spin.EventsFixtures do
  alias Spin.AccountsFixtures
  alias Spin.Events

  def event_fixture(host, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        "title" => "Community spin",
        "description" => "A test wheel"
      })

    {:ok, event} = Events.create_event(host, attrs)
    event
  end

  def participant_fixture(event) do
    participant_fixture(event, AccountsFixtures.user_fixture(), %{})
  end

  def participant_fixture(event, %Spin.Accounts.User{} = user) do
    participant_fixture(event, user, %{})
  end

  def participant_fixture(event, attrs) when is_map(attrs) do
    participant_fixture(event, AccountsFixtures.user_fixture(), attrs)
  end

  def participant_fixture(event, user, attrs) do
    name =
      Map.get(attrs, :display_name) ||
        Map.get(attrs, "display_name") ||
        "player#{System.unique_integer([:positive])}"

    {:ok, participant} = Events.join_event(event, user, %{display_name: name})
    participant
  end
end
