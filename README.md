# Bunchaway

An iPhone and Android app that helps a group of friends plan a trip: invite everyone, agree on dates and a place, and split the costs. Bunchaway keeps track of who owes what. It never moves money.

## What's here

- `supabase/migrations`: the database, including the rules on who can see and change what
- `supabase/tests`: checks for those rules

The iPhone (SwiftUI) and Android (Kotlin, Jetpack Compose) apps will share this database.

## Test the database rules

You need Postgres 16 or later running locally. Pass your `psql` connection options:

```sh
supabase/tests/run_local.sh -h localhost -U postgres
```

This drops and recreates a local database called `bunchaway_test`. It never touches the live project.

## Secrets

This repository is public. Keys, signing files and passwords stay out of it.
