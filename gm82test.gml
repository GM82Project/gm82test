#define __gm82test_init
    globalvar __gm82test_listen;__gm82test_listen=noone
    globalvar __gm82test_sock;__gm82test_sock=noone
    globalvar __gm82test_nochange;__gm82test_nochange=ds_list_create()
    globalvar __gm82test_directory;__gm82test_directory=working_directory
    globalvar __gm82test_ivi_scope,__gm82test_ivi_event,__gm82test_ivi_getting;
    globalvar __gm82test_benchmark_start_time;__gm82test_benchmark_start_time=0
    globalvar __gm82test_benchmark_end_time;__gm82test_benchmark_end_time=0
    
    globalvar gm82test_version;gm82test_version=060
    globalvar __gm82test_global_keys; __gm82test_global_keys=ds_list_create()
    globalvar __gm82test_global_iterator; __gm82test_global_iterator=0
    
    globalvar __gm82test_checked_for_con,__gm82test_conwrite;

#define test_is_stub
    return false


//----------------------testing-------------------------------------------------

#define assert
    ///assert(expression,expected,[message])
    //expression: value to check
    //expected: value to check against
    //message: optional string to append to the error message on failure
    
    repeat (1) {
        if (is_string(argument[0])!=is_string(argument[1])) break
        if (argument[0]!=argument[1]) break
        return 1
    }
    
    var __err;__err="ASSERT: "+string(argument[0])+pick(is_string(argument[0])," (real)"," (string)")+" != "+string(argument[1])+pick(is_string(argument[1])," (real)"," (string)")
    if (argument_count==3) __err+=" - "+string(argument[2])
    
    if (debug_mode) show_debug_message(__err)
    else show_error(__err,0)
    
    return 0


#define benchmark_start
    ///benchmark_start()
    //Starts a benchmark.
    __gm82test_benchmark_start_time=get_timer();


#define benchmark_end
    ///benchmark_end()
    //Returns the time taken since the benchmark started.
    __gm82test_benchmark_end_time=get_timer()
    return __gm82test_benchmark_end_time-__gm82test_benchmark_start_time


#define benchmark_report
    ///benchmark_report(name)
    //name: name of the benchmark
    //Reports a message on the result of the benchmark, in microseconds.
    show_message(argument0+": "+string(__gm82test_benchmark_end_time-__gm82test_benchmark_start_time)+" microseconds")


#define benchmark_end_and_report
    ///benchmark_end_and_report(name)
    //name: name of the benchmark
    //Ends and reports a message on the result of the benchmark, in microseconds.
    benchmark_end()
    benchmark_report(argument0)


#define debug_log
    ///debug_log(message)
    //message: string to be show in the debug console
    //Shows a message in the debug console
    if (!__gm82test_checked_for_con) {
        globalvar gm82con_version;
        if (gm82con_version>=100) {
            __gm82test_conwrite=code_compile('console_write(cc_darkyellow+"[debug] "+cc_gray+string(argument0)+vk_crlf)')
            __gm82test_checked_for_con=2
        } else __gm82test_checked_for_con=1
    }
    
    if (__gm82test_checked_for_con==2) code_execute(__gm82test_conwrite,argument0)
    show_debug_message(argument0)


#define trycatch
    ///trycatch(code/script)
    //code: string to execute
    //Returns whether the code executed caused an error. Get the error message with error_last.
    
    var __ret,__err;
    __err=error_is_enabled()
    if (__err) error_set_enabled(false)
    error_last=""
    if (is_string(argument0)) execute_string(argument0) else script_execute(argument0)
    __ret=error_occurred
    error_occurred=false
    if (__err) error_set_enabled(true)
    return __ret


//----------------------live path module----------------------------------------

#define test_path_reload
    ///test_path_reload()
    //Reloads all paths from disk.
    
    var __dir,__str,__f,__f2,__path;
    __dir=__gm82test_directory+"\paths\"

    __f=file_text_open_read(__dir+"index.yyd")
    do {
        __str=file_text_read_string(__f)
        file_text_readln(__f)
        if (__str!="") {
            __path=execute_string("return "+__str)
            path_clear_points(__path)
            __f2=file_text_open_read(__dir+__str+"\points.txt")
            do {
                string_token_start(file_text_read_string(__f2),",")
                file_text_readln(__f2)
                path_add_point(__path,real(string_token_next()),real(string_token_next()),real(string_token_next()))
            } until file_text_eof(__f2)
            file_text_close(__f2)
        }  
    } until file_text_eof(__f)
    file_text_close(__f)

//----------------------live room editor module---------------------------------

#define test_room_start
    ///test_room_start()
    //Initializes the live room editor module. This must be called before attempting to connect with the room editor.
    
    with (gm82core_object) {
        if (__gm82test_listen==noone) {
            object_event_add(gm82core_object,ev_step,ev_step_begin,"__gm82test_room_poll()")
            object_event_add(gm82core_object,ev_other,ev_room_start,"__gm82test_room_request()")
            __gm82test_listen=listener_create()
            listener_start(__gm82test_listen,0,4126,1)
        }
    }


#define test_room_status
    ///test_room_status()
    //returns: A status string with the state of the live connection to the room editor.
    //"offline": no connection is made.
    //"ready": waiting for the room editor.
    //"active": live session in progress.
    
    if (__gm82test_sock!=noone) return "active"
    if (__gm82test_listen!=noone) return "ready"
    return "offline"
    

#define test_room_exclude_object
    ///test_room_exclude_object(object)
    //object: object index to exclude
    //Adds an object to the exclusion list for live room reloads. These objects aren't destroyed, recreated or otherwise synced.
    
    ds_list_add(__gm82test_nochange,argument0)


#define __gm82test_room_poll
    if (listener_pending(__gm82test_listen)) {
        //currently if a second connection is made this will leak a buffer and a socket
        __gm82test_sock=socket_create()
        __gm82test_buf=buffer_create()
        listener_accept(__gm82test_listen,__gm82test_sock)
    }
    var __obj,__i;
    if (__gm82test_sock!=noone) {
        socket_receive(__gm82test_sock)
        while (socket_read_message(__gm82test_sock,__gm82test_buf)) {
            buffer_set_pos(__gm82test_buf,0)
            type=buffer_read_u8(__gm82test_buf)
            roomname=buffer_read_string(__gm82test_buf)
            if (roomname==room_get_name(room)) {
                //objects
                if (type==1) {
                    repeat (buffer_read_u16(__gm82test_buf)) {
                        __obj=buffer_read_u16(__gm82test_buf)
                        //if it isnt on the exclusion list
                        if (ds_list_find_index(__gm82test_nochange,__obj)==-1) {
                            //clear out all instances of this obj
                            with (__obj) if (object_index==__obj) {
                                //do room end before destroy to prevent memory leaks
                                event_perform(ev_other,ev_room_end)
                                instance_destroy()
                            }
                            repeat (buffer_read_u16(__gm82test_buf)) {
                                __i=instance_create(buffer_read_i32(__gm82test_buf),buffer_read_i32(__gm82test_buf),__obj)
                                if (instance_exists(__i)) {                            
                                    __i.image_xscale=buffer_read_double(__gm82test_buf)
                                    __i.image_yscale=buffer_read_double(__gm82test_buf)
                                    __i.image_angle=buffer_read_double(__gm82test_buf)
                                    __i.image_blend=buffer_read_u32(__gm82test_buf)
                                    __i.image_alpha=buffer_read_double(__gm82test_buf)
                                    with (__i) {
                                        execute_string(buffer_read_string(other.__gm82test_buf))
                                        event_perform(ev_other,ev_room_start)
                                    }
                                } else {
                                    //some instances might destroy themselves on create so we need to skip over its data
                                    buffer_read_double(__gm82test_buf)
                                    buffer_read_double(__gm82test_buf)
                                    buffer_read_double(__gm82test_buf)
                                    buffer_read_u32(__gm82test_buf)
                                    buffer_read_double(__gm82test_buf)
                                    buffer_read_string(__gm82test_buf)
                                }
                            }
                        } else {
                            //this object is excluded, so we skip all instances of it
                            //(the room editor does not have this kind of information)
                            repeat (buffer_read_u16(__gm82test_buf)) {
                                buffer_read_i32(__gm82test_buf)
                                buffer_read_i32(__gm82test_buf)
                                buffer_read_double(__gm82test_buf)
                                buffer_read_double(__gm82test_buf)
                                buffer_read_double(__gm82test_buf)
                                buffer_read_u32(__gm82test_buf)
                                buffer_read_double(__gm82test_buf)
                                buffer_read_string(__gm82test_buf)
                            }
                        }
                    }
                }
                //tiles
                if (type==2) {
                    /*
                    tiles arent implemented at the moment
                    repeat (buffer_read_u32(__gm82test_buf)) {
                        tile_layer_delete(buffer_read_i32(__gm82test_buf))
                    }
                    repeat (buffer_read_u32(__gm82test_buf)) {
                        tile_add
                    }*/
                }
            }
        }
    }


#define __gm82test_room_request
    if (__gm82test_sock!=noone) {
        buffer_clear(__gm82test_buf)
        buffer_write_u8(__gm82test_buf,1)
        socket_write_message(__gm82test_sock,__gm82test_buf)
        socket_send(__gm82test_sock)
    }


//-----------------------------------variables----------------------------------

//Instance reflection for Game Maker 8 (c) iwVerve 2025

#define variable_instance_get_all
    ///variable_instance_get_all(id)
    //id: instance to parse
    //returns: dsmap with all the instance's variables and their values
    var __map,__name;
    
    if (argument0>=100000) with (argument0) {
        __map=ds_map_create()
        repeat (__gm82_inst_meta_count(argument0)) {
            __name=__gm82_inst_meta_next()
            ds_map_add(__map,__name,variable_local_get(__name))
        }
        return __map
    }
    
    show_error("Error in function variable_instance_get_all: nonexisting instance ("+string(argument0)+")",0)
    return noone


#define variable_instance_count
    ///variable_instance_count(id)
    //id: instance to parse
    //returns: number of variables
    //Starts parsing instance variables, and returns the number of entries.
    //Use variable_instance_get_next() to iterate the count.
    
    __gm82test_ivi_scope=id
    __gm82test_ivi_event=event_type    
        
    if (argument0>=100000) if (instance_exists(argument0)) {
        __gm82test_ivi_getting=argument0
        return __gm82_inst_meta_count(argument0)
    }
    show_error("Error in function variable_instance_count: nonexisting instance ("+string(argument0)+")",0)
    return 0


#define variable_instance_get_next
    ///variable_instance_get_next()
    //Returns the next variable name when iterating instance variables.
    
    if (__gm82test_ivi_scope!=id or __gm82test_ivi_event!=event_type) {
        show_error("Error in function variable_instance_get_next: the iterator scope has expired. You need to get all variables immediately after starting the iterator.",0)
        return ""
    }
    if (!instance_exists(__gm82test_ivi_getting)) {
        show_error("Error in function variable_instance_get_next: the instance being iterated ("+string(argument0)+") ceased to exist!",0)
        return ""
    }
    
    return __gm82_inst_meta_next()

#define variable_global_get_all
    ///variable_global_get_all()
    //returns: dsmap with all the global variables and their values
    var __map,__name;
    __map=ds_map_create()
    
    repeat (variable_global_count()) {
        __name = variable_global_get_next();
        ds_map_add(__map, __name, variable_global_get(__name));
    }
    return __map


#define variable_global_count
    ///variable_global_count()
    //returns: number of variables
    //Starts parsing global variables, and returns the number of entries.
    //Use variable_global_get_next() to iterate the count.
    
    __gm82test_ivi_scope=id
    __gm82test_ivi_event=event_type    
    __gm82test_ivi_getting=-5
    
    ds_list_clear(__gm82test_global_keys);
    
    var __name,__i,__count;
    __count = __gm82_var_name_count();
    for (__i = 0; __i < __count; __i += 1) {
        __name = __gm82_var_name_get(__i);
        if (variable_global_exists(__name)) {
            ds_list_add(__gm82test_global_keys, __name);
        }
    }
    
    __gm82test_global_iterator = 0;
    return ds_list_size(__gm82test_global_keys);


#define variable_global_get_next
    ///variable_global_get_next()
    //Returns the next variable name when iterating global variables.
    
    if (__gm82test_ivi_scope!=id or __gm82test_ivi_event!=event_type) {
        show_error("Error in function variable_global_get_next: the iterator scope has expired. You need to get all variables immediately after starting the iterator.",0)
        return ""
    }
    
    var __name;
    if (__gm82test_global_iterator < ds_list_size(__gm82test_global_keys)) {
        __name = ds_list_find_value(__gm82test_global_keys, __gm82test_global_iterator);
        __gm82test_global_iterator += 1;
        return __name;
    }
    
    return ""
//
//