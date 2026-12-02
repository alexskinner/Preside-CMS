/**
 * @singleton
 *
 */
component extends="BaseAdapter" {

// PUBLIC API METHODS
	public string function escapeEntity( required string entityName ) {
		var escaped = '"#lcase(arguments.entityName)#"';
		return Replace( escaped, '.', '"."', "all" );
	}

	public boolean function requiresManualCommitForTransactions(){
		return false;
	}

	public array function getInsertSql( required string tableName, required array insertColumns, numeric noOfRows=1 ) {
		var sql = super.getInsertSql( argumentCollection=arguments );
		sql[1] &= " RETURNING *";
		return sql;
	}

	public boolean function supportsUpsertSql() {
		return true;
	}

	public array function getUpsertSql(
		  required string tableName
		, required array  insertColumns
		, required array  updateColumns
		, required array  conflictColumns
	) {
		var delim        = "";
		var col          = "";
		var sql          = "";
		var whereClause  = "";
		var setClauses   = "";
		var selectClause = "";
		var columnList   = "";

		if ( !ArrayLen( arguments.conflictColumns ) ) {
			throw(
				  type    = "PostgreSqlAdapter.Upsert.MissingConflictColumns"
				, message = "PostgreSQL upsert requires one or more conflict columns that map to a unique index"
			);
		}

		delim = "";
		for( col in arguments.conflictColumns ) {
			whereClause &= delim & escapeEntity( lcase( col ) ) & " IS NOT DISTINCT FROM :" & lcase( col );
			delim = " AND ";
		}

		if ( !ArrayLen( arguments.updateColumns ) ) {
			arguments.updateColumns = [ arguments.conflictColumns[ 1 ] ];
		}

		delim = "";
		for( col in arguments.updateColumns ) {
			setClauses &= delim & escapeEntity( lcase( col ) ) & " = :set__" & col;
			delim = ", ";
		}

		delim = "";
		for( col in arguments.insertColumns ) {
			columnList   &= delim & escapeEntity( lcase( col ) );
			selectClause &= delim & ":" & lcase( col );
			delim = ", ";
		}

		sql = "WITH upd AS ( UPDATE " & escapeEntity( arguments.tableName ) & " SET " & setClauses & " WHERE " & whereClause & " RETURNING * ), ins AS ( INSERT INTO " & escapeEntity( arguments.tableName ) & " ( " & columnList & " ) SELECT " & selectClause & " WHERE NOT EXISTS ( SELECT 1 FROM upd ) RETURNING * ) SELECT * FROM upd UNION ALL SELECT * FROM ins";

		return [ sql ];
	}

	public string function getInsertReturnType(){
		return 'recordset';
	}

	public string function getGeneratedKey(required any result){
		return arguments.result.id ?: "";
	}


	public string function getColumnDBType( required string dataType, string extraInfo ){
		if (arguments.extraInfo == "autoIncrement"){
			return "serial";
		} else {
			switch( arguments.dataType ) {
				case "datetime":
					return "timestamp";
				case "longtext":
				case "mediumtext":
					return "text";
				case "double":
					return "float";
				case "bit":
					return "bool";
				case "tinyint":
					return "smallint";
				default:
					return arguments.dataType;
			}
		}
	}

	public string function getColumnDefinitionSql(
		  required string   columnName
		, required string   dbType
		,          numeric  maxLength     = 0
		,          boolean  nullable      = true
		,          boolean  primaryKey    = false
		,          boolean  autoIncrement = false

	) {

		var columnDef  = escapeEntity( arguments.columnName );
		var isNullable = not arguments.primaryKey and ( arguments.nullable or StructKeyExists( arguments, 'defaultValue' ) );

		if ( arguments.autoIncrement ) {
			   columnDef &= " serial";
			   arguments.maxLength = 0;
		} else {
		   switch( arguments.dbType ) {
				case "datetime":
				   columnDef &= " timestamp";
				   break;
			case "longtext":
			case "mediumtext":
				   columnDef &= " text";
				   break;
				case "double":
					   columnDef &= " float";
					   arguments.maxLength = 0;
					   break;
				case "tinyint":
				   columnDef &= " smallint";
				   arguments.maxLength = 0;
				   break;
				case "bit":
				   columnDef &= " boolean";
				   arguments.maxLength = 0;
				   break;
				case "bigint":
				case "int":
				case "float":
				case "text":
				   arguments.maxLength = 0;
				   columnDef &= " #arguments.dbType#";
				   break;
				default:
				   columnDef &= " #arguments.dbType#";
				   break;
			}
		}


		if ( arguments.dbType == "varchar" and not arguments.maxLength ) {
			arguments.maxLength = 200;
		}

		if ( arguments.maxLength ) {
			columnDef &= "(#arguments.maxLength#)";
		}

		if ( arguments.primaryKey ) {
			columnDef &= " primary key";
		}

		columnDef &= ( isNullable ? " null" : " not null" );

		return columnDef;
	}


	public numeric function getTableNameMaxLength() {
		return 63;
	}

	public string function getAlterColumnSql(
		  required string  tableName
		, required string  columnName
		, required string  dbType
		,          string  defaultValue
		,          numeric maxLength     = 0
		,          boolean nullable      = true
		,          boolean primaryKey    = false
		,          boolean autoIncrement = false
		,          string  newName       = arguments.columnName


	) {
		var columnDef = getColumnDefinitionAlterSql(
			  columnName    = arguments.newName
			, dbType        = arguments.dbType
			, defaultValue  = arguments.defaultValue
			, maxLength     = arguments.maxLength
			, nullable      = arguments.nullable
			, autoIncrement = arguments.autoIncrement
		);

		if(structKeyExists(columnDef, "columnType")){
			var qAlter = "alter table " & escapeEntity( arguments.tableName ) &" alter column "& columnDef.columnType;
		}
		if(len(columnDef.columnSet)){
			qAlter &= ", alter column " & columnDef.columnSet;
		}
		return qAlter;
	}

	public string function getTableDefinitionSql( required string tableName, required string columnSql ) {
		return 'create table '& escapeEntity( arguments.tableName ) &' ( '& arguments.columnSql &' ) ';
	}

	public string function getDropForeignKeySql( required string foreignKeyName, required string tableName) {
		return "alter table "& escapeEntity( arguments.tableName ) &" drop constraint " & escapeEntity( arguments.foreignKeyName );
	}

	public string function getDropIndexSql( required string indexName, required string tableName ) {
		return "drop index " & escapeEntity( arguments.indexName );
	}

	public string function getUpdateSql(
		  required string tableName
		, required array  updateColumns
		, required any    filter
		,          string tableAlias = ""
		,          array  joins      = []
	) {
		var sql      = "update " & escapeEntity( arguments.tableName );
		var delim    = "";
		var col      = "";
		var hasAlias = Len( Trim( arguments.tableAlias ) );
		var entity   = "";

		if ( hasAlias ) {
			sql &= " " & escapeEntity( arguments.tableAlias );
		}
		sql &= " set";

		for( col in arguments.updateColumns ) {
			entity = hasAlias && ListLen( col, "." ) eq 1 ? "#arguments.tableAlias#.#col#" : col;
			sql &= delim & " " & escapeEntity( entity ) & " = :set__" & col;
			delim = ",";
		}

		if ( ArrayLen( arguments.joins ) && hasAlias ) {
			sql &= " where " & escapeEntity( arguments.tableAlias ) & "." & escapeEntity( "id" ) & " in (";
			sql &= " select " & escapeEntity( arguments.tableAlias ) & "." & escapeEntity( "id" );
			sql &= " from " & escapeEntity( arguments.tableName ) & " " & escapeEntity( arguments.tableAlias );
			sql &= getJoinSql(
				  tableName  = arguments.tableName
				, tableAlias = arguments.tableAlias
				, joins      = arguments.joins
			);
			sql &= getClauseSql(
				  tableAlias = arguments.tableAlias
				, filter     = arguments.filter
			);
			sql &= " )";
		} else {
			sql &= getClauseSql(
				  tableAlias = arguments.tableAlias
				, filter     = arguments.filter
			);
		}

		return sql;
	}

	public string function getDeleteSql(
		  required string tableName
		, required any    filter
		,          string tableAlias = ""
		,          array  joins      = []
	) {
		var sql      = "delete from ";
		var hasAlias = Len( Trim( arguments.tableAlias ) );

		if ( hasAlias ) {
			sql &= escapeEntity( arguments.tableName ) & " as " & escapeEntity( arguments.tableAlias );
		} else {
			sql &= escapeEntity( arguments.tableName );
		}

		if ( ArrayLen( arguments.joins ) && hasAlias ) {
			sql &= " where " & escapeEntity( arguments.tableAlias ) & "." & escapeEntity( "id" ) & " in (";
			sql &= " select " & escapeEntity( arguments.tableAlias ) & "." & escapeEntity( "id" );
			sql &= " from " & escapeEntity( arguments.tableName ) & " " & escapeEntity( arguments.tableAlias );
			sql &= getJoinSql(
				  tableName  = arguments.tableName
				, tableAlias = arguments.tableAlias
				, joins      = arguments.joins
			);
			sql &= getClauseSql(
				  filter     = arguments.filter
				, tableAlias = arguments.tableAlias
			);
			sql &= " )";

			return sql;
		}

		return sql & getClauseSql(
			  filter     = arguments.filter
			, tableAlias = arguments.tableAlias
		);
	}

	public string function getSelectSql(
		  required string  tableName
		, required array   selectColumns
		,          any     filter        = {}
		,          string  orderBy       = ""
		,          string  having        = ""
		,          string  groupBy       = ""
		,          string  tableAlias    = ""
		,          array   joins         = []
		,          numeric maxRows       = 0
		,          numeric startRow      = 1
		,          boolean distinct      = false

	) {
		var sql   = arguments.distinct ? "select distinct" : "select";
		var delim = " ";
		var col   = "";

		for( col in arguments.selectColumns ){
			sql &= delim & col;
			delim = ", ";
		}

		sql &= " from " & escapeEntity( arguments.tableName );
		if ( Len( arguments.tableAlias ) ) {
			sql &= " " & escapeEntity( arguments.tableAlias );
		}

		if ( ArrayLen( arguments.joins ) ) {
			sql &= getJoinSql(
				  tableName  = arguments.tableName
				, tableAlias = arguments.tableAlias
				, joins      = arguments.joins
			);
		}

		sql &= getClauseSql( tableAlias = arguments.tableAlias, filter = arguments.filter );

		if ( Len( Trim( arguments.groupBy ) ) ) {
			sql &= " group by " & arguments.groupBy;
		} else if ( containsAggregateFunctions( sql ) ) {
			var newGroupBy = "";
			delim = " ";
			for( col in arguments.selectColumns ){
				if ( !containsAggregateFunctions( col ) ) {
					newGroupBy &= delim & REReplaceNoCase( col, "\s+as\s+""?\w+""?", "", "one" );
					delim = ", ";
				}
			}
			if ( Len( Trim( newGroupBy ) ) ) {
				sql &= " group by " & newGroupBy;
			}
		}

		if ( Len( Trim ( arguments.having ) ) ) {
			sql &= " having " & arguments.having;
		}

		sql = applyOrderByAndMaxRowsSql( sql=sql, orderBy=arguments.orderBy, maxRows=arguments.maxRows, startRow=arguments.startRow );

		return sql;
	}

	public string function applyOrderByAndMaxRowsSql( required string sql, string orderBy="", numeric maxRows=0, numeric startRow=1 ) {
		var sql = arguments.sql;
		if ( Len( Trim ( arguments.orderBy ) ) ) {
			sql &= " order by " & arguments.orderBy;
		}
		if ( arguments.maxRows ) {
			sql &= " limit " & arguments.maxRows & " offset " & arguments.startRow-1;
		}
		return sql;
	}

	public string function getIfNullStatement( required string statement, required string alternativeStatement, required string alias ) {
		return "Coalesce( #arguments.statement#, #arguments.alternativeStatement# ) as #arguments.alias#";
	}

	public boolean function canToggleForeignKeyChecks() {
		return false;
	}

	public string function getToggleForeignKeyChecks(
		  required boolean checksEnabled
		, required string  tableName
	) {
		return "alter table "& escapeEntity(arguments.tableName) &" "&( arguments.checksEnabled ? 'enable' : 'disable' ) & " trigger all";
	}

	private boolean function containsAggregateFunctions( required string sql ) {
		return ReFindNoCase( "\b(SUM|COUNT|AVG|MIN|MAX|GROUP_CONCAT|STRING_AGG)\s*\(", arguments.sql );
	}

	public string function getConcatenationSql( required string leftExpression, required string rightExpression ) {
		return "#leftExpression# || #rightExpression#";
	}

	public string function getGroupConcatSql( required string expression, boolean distinct=false ) {
		return "string_agg( #arguments.distinct ? 'distinct ' : ''#(#arguments.expression#)" & "::text, ',' )";
	}

	public string function getLikeOperator() {
		return "ilike";
	}

	public string function getCaseInsensitiveCompareSql( required string leftExpression, required string rightExpression ) {
		return "lower( #arguments.leftExpression# ) = lower( #arguments.rightExpression# )";
	}

	public string function getUnixTimestampSql( required string expression ) {
		return "extract( epoch from #arguments.expression# )";
	}

	public string function getFromUnixTimeSql( required string expression ) {
		return "to_timestamp( #arguments.expression# )";
	}

	public boolean function supportsGroupBySingleField() {
		return true;
	}

	public boolean function isPostgreSql() {
		return true;
	}

	public string function sqlDataTypeToCfSqlDatatype( required string sqlDataType ) {
		switch( arguments.sqlDataType ){
			case "bigint signed":
			case "int unsigned":
			case "bigint":
				return "cf_sql_bigint";
			case "binary":
				return "cf_sql_binary";
			case "bit":
			case "bool":
			case "boolean":
				return "cf_sql_bit";
			case "blob":
				return "cf_sql_blob";
			case "char":
				return "cf_sql_char";
			case "date":
				return "cf_sql_date";
			case "decimal":
				return "cf_sql_decimal";
			case "double":
			case "double precision":
			case "real":
				return "cf_sql_double";
			case "mediumint signed":
			case "mediumint unsigned":
			case "int signed":
			case "mediumint":
			case "int":
			case "integer":
				return "cf_sql_integer";
			case "mediumblob":
			case "longblob":
			case "tinyblob":
				return "cf_sql_longvarbinary";
			case "text":
				return "cf_sql_longvarchar";
			case "mediumtext":
			case "longtext":
				return "cf_sql_longvarchar";
			case "numeric":
			case "bigint unsigned":
				return "cf_sql_numeric";
			case "float":
				return "cf_sql_real";
			case "smallint signed":
			case "smallint unsigned":
			case "tinyint signed":
			case "tinyint":
			case "smallint":
				return "cf_sql_smallint";
			case "datetime":
			case "timestamp":
				return "cf_sql_timestamp";
			case "tinyint unsigned":
				return "cf_sql_tinyint";
			case  "varbinary":
				return "cf_sql_varbinary";
			case "varchar":
			case "tinytext":
			case "enum":
			case "set":
				return "cf_sql_varchar";
			default:
				return "cf_sql_varchar";
		}
	}


	public boolean function supportsRenameInAlterColumnStatement() {
		return false;
	}

	public string function getRenameColumnSql( required string tableName, required string oldColumnName, required string newColumnName ) {
		return "alter table #escapeEntity( arguments.tableName )# rename #escapeEntity( arguments.oldColumnName )#  to #escapeEntity( arguments.newColumnName )#";
	}

	private struct function getColumnDefinitionAlterSql(
				 required string   columnName
			   , required string   dbType
			   ,          numeric  maxLength     = 0
			   ,          boolean  nullable      = true
			   ,          boolean  primaryKey    = false
			   ,          boolean  autoIncrement = false

	   ) {
			var columnAlter   = structNew();
			var columnType    = escapeEntity( arguments.columnName );
			var escapedColumn = escapeEntity( arguments.columnName );

			columnType &= " Type";

			var isNullable = not arguments.primaryKey and ( arguments.nullable or StructKeyExists( arguments, 'defaultValue' ) );

			if ( arguments.autoIncrement ) {
				// "serial" doesn't work for ALTER - it's just a convenience type for column creation
				columnType &= " int";
				arguments.maxLength = 0;
			} else {
				switch( arguments.dbType ) {
					case "datetime":
						columnType &= " timestamp";
						break;
					case "longtext":
					case "mediumtext":
						columnType &= " text";
						break;
					case "double":
						columnType &= " float";
						arguments.maxLength = 0;
						break;
					case "tinyint":
						columnType &= " smallint USING (" & escapedColumn & "::smallint)";
						arguments.maxLength = 0;
						break;
					case "bit":
						arguments.maxLength = 0;
						columnType &= " boolean USING (" & escapedColumn & "::int::boolean)";
						break;
					case "bigint":
					case "int":
					case "float":
						arguments.maxLength = 0;
						columnType &= " #arguments.dbType# USING (" & escapedColumn & "::" & arguments.dbType & ")";
						break;
					case "text":
						arguments.maxLength = 0;
						columnType &= " #arguments.dbType#";
						break;
					default:
						columnType &= " #arguments.dbType#";
					break;
				}
			}

			if ( arguments.dbType == "varchar" and not arguments.maxLength ) {
				arguments.maxLength = 200;
			}

			if ( arguments.maxLength ) {
				columnType &= "(#arguments.maxLength#)";
			}

			columnAlter['columnSet'] = escapeEntity( arguments.columnName ) & ( isNullable ? " Drop not null" : " Set not null" );
			columnAlter['columnType'] = columnType;
			return columnAlter;
	}

	public string function getDatabaseNameSql() {
		return "select current_database() as db";
	}

	public string function getAllTablesSql() {
		return "select table_name from information_schema.tables where table_type = 'BASE TABLE' and table_schema = current_schema()";
	}


	public string function getAllForeignKeysSql() {
		return "select tc.table_name       as table_name
	                 , kcu.column_name    as column_name
	                 , ccu.table_name     as referenced_table_name
	                 , ccu.column_name    as referenced_column_name
	                 , tc.constraint_name as constraint_name
	           from information_schema.table_constraints as tc
	           join information_schema.key_column_usage  as kcu
	             on tc.constraint_name = kcu.constraint_name
	            and tc.table_schema    = kcu.table_schema
	           join information_schema.constraint_column_usage as ccu
	             on ccu.constraint_name = tc.constraint_name
	            and ccu.table_schema    = tc.table_schema
	           where tc.constraint_type = 'FOREIGN KEY'
	             and tc.table_schema    = current_schema()";
	}
}
