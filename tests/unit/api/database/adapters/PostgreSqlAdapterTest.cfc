<cfcomponent output="false" extends="mxunit.framework.TestCase">

	<cffunction name="test01_escapeEntity_shouldSurroundEntityInDoubleQuotes" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """myentity"""
			var result   = adapter.escapeEntity( "myEntity" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test01_1_escapeEntity_shouldEscapeEachPartOfDotDelimitedEntity" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """some_alias_perhaps"".""some_column"""
			var result   = adapter.escapeEntity( "some_alias_perhaps.some_column" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test02_getColumnDBType_shouldMapMediumtextToText" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = "text";
			var result   = adapter.getColumnDBType( "mediumtext" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test02_1_getColumnDBType_shouldMapLongtextToText" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = "text";
			var result   = adapter.getColumnDBType( "longtext" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test02_2_getColumnDBType_shouldMapTinyintToSmallint" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = "smallint";
			var result   = adapter.getColumnDBType( "tinyint" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test03_getColumnDefinitionSql_shouldReturnPostgreSqlFormattedBasicColumnDefinition" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """mycolumn"" varchar(200) null";
			var result   = adapter.getColumnDefinitionSql(
				  columnName = "mycolumn"
				, dbType     = "varchar"
				, maxLength  = 200
				, nullable   = true
			);

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test03_1_getColumnDefinitionSql_shouldMapMediumtextToText" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """mycolumn"" text null";
			var result   = adapter.getColumnDefinitionSql(
				  columnName = "mycolumn"
				, dbType     = "mediumtext"
				, nullable   = true
			);

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test03_2_getColumnDefinitionSql_shouldMapTinyintToSmallint" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """mycolumn"" smallint not null";
			var result   = adapter.getColumnDefinitionSql(
				  columnName = "mycolumn"
				, dbType     = "tinyint"
				, nullable   = false
			);

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test03_3_getColumnDefinitionSql_shouldMapBitToBoolean" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """mycolumn"" boolean null";
			var result   = adapter.getColumnDefinitionSql(
				  columnName = "mycolumn"
				, dbType     = "bit"
				, nullable   = true
			);

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test04_getSelectSql_shouldPassThroughCallerGroupBy" returntype="void">
		<cfscript>
			var adapter    = _getAdapter();
			var result     = adapter.getSelectSql(
				  tableName     = "page"
				, selectColumns = [ "page._hierarchy_slug as ""full_slug""", "Count(*) as cnt" ]
				, groupBy       = "page.id"
			);
			var groupByPos = FindNoCase( "group by", result );
			var groupBySql = groupByPos ? Mid( result, groupByPos, Len( result ) ) : "";

			super.assert( groupByPos, "Should include GROUP BY clause from caller" );
			super.assert( FindNoCase( "page.id", groupBySql ), "Should pass through caller GROUP BY" );
			super.assert( !FindNoCase( "as Temp", result ), "Should not rewrite into Temp subquery" );
		</cfscript>
	</cffunction>

	<cffunction name="test05_getSelectSql_shouldAutoGroupByWhenAggregatesPresentAndNoGroupBy" returntype="void">
		<cfscript>
			var adapter    = _getAdapter();
			var result     = adapter.getSelectSql(
				  tableName     = "test"
				, selectColumns = [ "test.col as myalias", "Sum(test.value) as total" ]
			);
			var groupByPos = FindNoCase( "group by", result );
			var groupBySql = groupByPos ? Mid( result, groupByPos, Len( result ) ) : "";

			super.assert( groupByPos, "Should include GROUP BY clause when aggregate functions are present" );
			super.assert( FindNoCase( "test.col", groupBySql ), "Should include non-aggregate column in GROUP BY" );
			super.assert( !FindNoCase( "as myalias", groupBySql ), "Should strip unquoted alias from GROUP BY clause" );
		</cfscript>
	</cffunction>

	<cffunction name="test05_1_getSelectSql_shouldDetectGroupConcatAndCountWithSpace" returntype="void">
		<cfscript>
			var adapter = _getAdapter();
			var result  = adapter.getSelectSql(
				  tableName     = "test"
				, selectColumns = [ "test.col", "group_concat( test.value ) as vals", "count ( * ) as cnt" ]
			);

			super.assert( FindNoCase( "group by", result ), "Should auto GROUP BY for group_concat/count (" );
			super.assert( FindNoCase( "test.col", result ), "Should include non-aggregate column" );
		</cfscript>
	</cffunction>

	<cffunction name="test06_getInsertSql_shouldReturnReturningClause" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = ["insert into ""event_category"" ( ""col_a"", ""col_b"" ) values ( :col_a, :col_b ) RETURNING *"];
			var result   = adapter.getInsertSql(
				  tableName     = "event_category"
				, insertColumns = [ "col_a", "col_b" ]
			);

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test07_supportsUpsertSql_shouldReturnTrue" returntype="void">
		<cfscript>
			var adapter = _getAdapter();
			super.assertTrue( adapter.supportsUpsertSql() );
		</cfscript>
	</cffunction>

	<cffunction name="test08_getUpsertSql_shouldUseNullSafeCTEApproach" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var result   = adapter.getUpsertSql(
				  tableName       = "system_config"
				, insertColumns   = [ "category", "setting", "value", "tenant_id" ]
				, updateColumns   = [ "value" ]
				, conflictColumns = [ "category", "setting", "tenant_id" ]
			);

			super.assert( FindNoCase( "WITH upd AS", result[1] ), "Should use CTE approach with upd" );
			super.assert( FindNoCase( "ins AS", result[1] ), "Should use CTE approach with ins" );
			super.assert( FindNoCase( "IS NOT DISTINCT FROM", result[1] ), "Should use IS NOT DISTINCT FROM for NULL-safe comparison" );
			super.assert( FindNoCase( "UNION ALL", result[1] ), "Should use UNION ALL to combine UPDATE and INSERT results" );
			super.assert( !FindNoCase( "ON CONFLICT", result[1] ), "Should not use ON CONFLICT approach" );
		</cfscript>
	</cffunction>

	<cffunction name="test09_sqlDataTypeToCfSqlDatatype_shouldReturnCfEquivalentForPostgreSqlDatatypes" returntype="void">
		<cfscript>
			var adapter = _getAdapter();
			var matrix  = {
				  cf_sql_bigint        = [ "bigint signed", "int unsigned", "bigint"                                             ]
				, cf_sql_integer       = [ "mediumint signed", "mediumint unsigned", "int signed", "mediumint", "int", "integer" ]
				, cf_sql_smallint      = [ "smallint signed", "smallint unsigned", "tinyint signed", "tinyint", "smallint"       ]
				, cf_sql_timestamp     = [ "datetime", "timestamp"                                                               ]
				, cf_sql_longvarchar   = [ "text", "mediumtext", "longtext"                                                      ]
			};
			var cfType    = "";
			var pgType    = "";
			var result    = "";

			for( cfType in matrix ){
				for( pgType in matrix[ cfType ] ) {
					result = adapter.sqlDataTypeToCfSqlDatatype( pgType );
					super.assertEquals( cfType, result, "Cf type for [#pgType#] should be [#cfType#]. [#result#] was returned instead" );
				}
			}
		</cfscript>
	</cffunction>

	<cffunction name="test10_getSelectSql_shouldUseLimitOffsetSyntax" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = """id"" from ""event"" limit 10 offset 10";
			var result   = adapter.getSelectSql(
				  tableName     = "event"
				, selectColumns = [ """id""" ]
				, maxRows       = 10
				, startRow      = 11
			);

			super.assert( FindNoCase( expected, result ), "Should use LIMIT OFFSET syntax" );
		</cfscript>
	</cffunction>

	<cffunction name="test11_getSelectSql_shouldNotRewriteGroupByIntoTempSubquery" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var result   = adapter.getSelectSql(
				  tableName     = "admin_notification"
				, tableAlias    = "admin_notification"
				, selectColumns = [ "admin_notification.topic" ]
				, groupBy       = "admin_notification.topic"
			);

			super.assert( FindNoCase( "group by admin_notification.topic", result ), "Should pass through GROUP BY" );
			super.assert( !FindNoCase( "as Temp", result ), "Should not include Temp subquery alias" );
			super.assert( !ReFindNoCase( "^\s*,", result ), "Should not start with a comma" );
		</cfscript>
	</cffunction>

	<cffunction name="test12_getUpsertSql_shouldUseSelectFormNotValues" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var result   = adapter.getUpsertSql(
				  tableName       = "system_config"
				, insertColumns   = [ "category", "setting", "value", "tenant_id", "site" ]
				, updateColumns   = [ "value" ]
				, conflictColumns = [ "category", "setting", "tenant_id", "site" ]
			);

			super.assert( FindNoCase( "WITH upd AS", result[1] ), "Should use CTE approach with upd" );
			super.assert( FindNoCase( "ins AS", result[1] ), "Should use CTE approach with ins" );
			super.assert( FindNoCase( "IS NOT DISTINCT FROM", result[1] ), "Should use IS NOT DISTINCT FROM for NULL-safe comparison" );
			super.assert( FindNoCase( "INSERT INTO", result[1] ), "Should use INSERT INTO" );
			super.assert( FindNoCase( "SELECT :", result[1] ), "Should use SELECT form for insert values" );
			super.assert( !FindNoCase( "values (", result[1] ), "Should not use VALUES form" );
			super.assert( FindNoCase( "UNION ALL", result[1] ), "Should use UNION ALL to return rows from both UPDATE and INSERT paths" );
			super.assert( FindNoCase( "SELECT * FROM upd", result[1] ), "Should select from upd CTE to return updated rows" );
			super.assert( FindNoCase( "SELECT * FROM ins", result[1] ), "Should select from ins CTE to return inserted rows" );
			super.assert( !FindNoCase( "ON CONFLICT", result[1] ), "Should not use ON CONFLICT" );
		</cfscript>
	</cffunction>

	<cffunction name="test13_getIfNullStatement_shouldUseCoalesce" returntype="void">
		<cfscript>
			var adapter  = _getAdapter();
			var expected = "Coalesce( a, b ) as c";
			var result   = adapter.getIfNullStatement( "a", "b", "c" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test14_requiresManualCommitForTransactions_shouldReturnFalse" returntype="void">
		<cfscript>
			super.assertFalse( _getAdapter().requiresManualCommitForTransactions() );
		</cfscript>
	</cffunction>

	<cffunction name="test15_canToggleForeignKeyChecks_shouldReturnFalse" returntype="void">
		<cfscript>
			super.assertFalse( _getAdapter().canToggleForeignKeyChecks() );
		</cfscript>
	</cffunction>

	<cffunction name="test16_getAllTablesSql_shouldUseBaseTableAndCurrentSchema" returntype="void">
		<cfscript>
			var result = _getAdapter().getAllTablesSql();

			super.assert( FindNoCase( "BASE TABLE", result ), "Should filter BASE TABLE" );
			super.assert( FindNoCase( "current_schema()", result ), "Should scope to current_schema()" );
			super.assert( !FindNoCase( "current_database()", result ), "Should not use current_database() for schema" );
		</cfscript>
	</cffunction>

	<cffunction name="test17_getAllForeignKeysSql_shouldUseUppercaseForeignKeyAndCurrentSchema" returntype="void">
		<cfscript>
			var result = _getAdapter().getAllForeignKeysSql();

			super.assert( FindNoCase( "FOREIGN KEY", result ), "Should use uppercase FOREIGN KEY constraint type" );
			super.assert( FindNoCase( "current_schema()", result ), "Should scope to current_schema()" );
		</cfscript>
	</cffunction>

	<cffunction name="test18_getUpdateSql_shouldEscapeSetColumnNames" returntype="void">
		<cfscript>
			var result = _getAdapter().getUpdateSql(
				  tableName      = "website_applied_permission"
				, updateColumns  = [ "user", "granted" ]
				, filter         = { id="abc" }
				, tableAlias     = "website_applied_permission"
			);

			super.assert( FindNoCase( """user""", result ), "Should escape reserved user column" );
			super.assert( FindNoCase( """granted""", result ), "Should escape granted column" );
		</cfscript>
	</cffunction>

	<cffunction name="test19_getUpdateSql_withJoins_shouldUseIdInSubquery" returntype="void">
		<cfscript>
			var joins = [{
				  tablename    = "related"
				, tablealias   = "related"
				, tablecolumn  = "id"
				, jointotable  = "website_applied_permission"
				, jointocolumn = "related"
				, type         = "inner"
			}];
			var result = _getAdapter().getUpdateSql(
				  tableName      = "website_applied_permission"
				, updateColumns  = [ "granted" ]
				, filter         = "related.x = :x"
				, tableAlias     = "website_applied_permission"
				, joins          = joins
			);

			super.assert( FindNoCase( " in (", result ), "Should use IN subquery for joined updates" );
			super.assert( FindNoCase( "select ""website_applied_permission"".""id""", result ), "Should select alias.id in subquery" );
			super.assert( !FindNoCase( " from ""related""", Left( result, FindNoCase( " in (", result ) ) ), "Should not use FROM join rewrite before WHERE IN" );
		</cfscript>
	</cffunction>

	<cffunction name="test20_getDeleteSql_withJoins_shouldUseIdInSubquery" returntype="void">
		<cfscript>
			var joins = [{
				  tablename    = "related"
				, tablealias   = "related"
				, tablecolumn  = "id"
				, jointotable  = "page"
				, jointocolumn = "related"
				, type         = "inner"
			}];
			var result = _getAdapter().getDeleteSql(
				  tableName  = "page"
				, filter     = "related.x = :x"
				, tableAlias = "page"
				, joins      = joins
			);

			super.assert( FindNoCase( "delete from ""page"" as ""page""", result ), "Should delete from aliased table" );
			super.assert( FindNoCase( " in (", result ), "Should use IN subquery for joined deletes" );
			super.assert( FindNoCase( "select ""page"".""id""", result ), "Should select page.id in subquery" );
			super.assert( !FindNoCase( "delete from ""page"" as ""page"" inner join", result ), "Should not use invalid join delete syntax" );
		</cfscript>
	</cffunction>

	<cffunction name="test21_getGroupConcatSql_shouldUseStringAgg" returntype="void">
		<cfscript>
			var adapter = _getAdapter();

			super.assertEquals( "string_agg( (col.id)::text, ',' )", adapter.getGroupConcatSql( "col.id" ) );
			super.assertEquals( "string_agg( distinct (col.id)::text, ',' )", adapter.getGroupConcatSql( "col.id", true ) );
		</cfscript>
	</cffunction>

	<cffunction name="test22_getLikeOperator_shouldReturnIlike" returntype="void">
		<cfscript>
			super.assertEquals( "ilike", _getAdapter().getLikeOperator() );
		</cfscript>
	</cffunction>

	<cffunction name="test23_getCaseInsensitiveCompareSql_shouldUseLower" returntype="void">
		<cfscript>
			var expected = "lower( login_id ) = lower( :login_id )";
			var result   = _getAdapter().getCaseInsensitiveCompareSql( "login_id", ":login_id" );

			super.assertEquals( expected, result );
		</cfscript>
	</cffunction>

	<cffunction name="test24_epochHelpers_shouldUseExtractAndToTimestamp" returntype="void">
		<cfscript>
			var adapter = _getAdapter();

			super.assertEquals( "extract( epoch from created )", adapter.getUnixTimestampSql( "created" ) );
			super.assertEquals( "to_timestamp( 123 )", adapter.getFromUnixTimeSql( "123" ) );
		</cfscript>
	</cffunction>

	<cffunction name="test25_supportsGroupBySingleField_shouldReturnTrue" returntype="void">
		<cfscript>
			super.assertTrue( _getAdapter().supportsGroupBySingleField() );
		</cfscript>
	</cffunction>

	<cffunction name="test26_isPostgreSql_shouldReturnTrue" returntype="void">
		<cfscript>
			super.assertTrue( _getAdapter().isPostgreSql() );
		</cfscript>
	</cffunction>

<!--- test helpers --->
	<cffunction name="_getAdapter" access="private" returntype="any" output="false">
		<cfscript>
			var mockedDbInfo = querySim( "database_productname,database_version
			    PostgreSQL | 18.0.0"
			);

			return new preside.system.services.database.adapters.PostgreSqlAdapter( dbInfo=mockedDbInfo, dsn="preside" );
		</cfscript>
	</cffunction>
</cfcomponent>
