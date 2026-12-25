#!/bin/sh
# Runs the rule tests on a throwaway local Postgres database. Pass psql connection options as arguments.
set -e
cd "$(dirname "$0")"
psql "$@" -q -d postgres -c 'drop database if exists bunchaway_test' -c 'create database bunchaway_test'
psql "$@" -q -v ON_ERROR_STOP=1 -d bunchaway_test -f local_auth_stub.sql
for f in ../migrations/*.sql; do psql "$@" -q -v ON_ERROR_STOP=1 -d bunchaway_test -f "$f"; done
psql "$@" -q -v ON_ERROR_STOP=1 -d bunchaway_test -f rules_test.sql 2>&1 >/dev/null | sed 's/^psql:[^ ]* //'
