if db_id('WardFlow') is null create database WardFlow;
go
use WardFlow;
go
if schema_id('staging') is null exec ('create schema staging');
if schema_id('core')    is null exec ('create schema core');
if schema_id('report')  is null exec ('create schema report');
if schema_id('answers') is null exec ('create schema answers');   -- only the tests read this
go
